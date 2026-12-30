//! One JSON file per feature page in the OS cache directory, so page state
//! lives on disk instead of in memory. Missing or corrupt files read as "".

use qtbridge::{QmlObject, qobject};
use serde::de::IgnoredAny;
use std::{
    fs,
    io::Write,
    path::{Path, PathBuf},
    sync::{OnceLock, mpsc},
};

const KEYS: [&str; 7] = ["neat", "sync", "hunt", "alter", "space", "dice", "swap"];

type Job = Box<dyn FnOnce() + Send>;

// One worker keeps reads behind the writes queued before them.
fn queue(job: impl FnOnce() + Send + 'static) {
    static WORKER: OnceLock<mpsc::Sender<Job>> = OnceLock::new();
    let sender = WORKER.get_or_init(|| {
        let (sender, jobs) = mpsc::channel::<Job>();
        std::thread::spawn(move || jobs.into_iter().for_each(|job| job()));
        sender
    });
    let _ = sender.send(Box::new(job));
}

fn root() -> Option<PathBuf> {
    Some(dirs::cache_dir()?.join("fartools/pages"))
}

fn file(dir: &Path, key: &str) -> Option<PathBuf> {
    KEYS.contains(&key).then(|| dir.join(format!("{key}.json")))
}

fn read(dir: &Path, key: &str) -> String {
    file(dir, key)
        .and_then(|path| fs::read_to_string(path).ok())
        .filter(|text| serde_json::from_str::<IgnoredAny>(text).is_ok())
        .unwrap_or_default()
}

fn write(dir: &Path, key: &str, data: &str) -> std::io::Result<()> {
    let Some(path) = file(dir, key) else {
        return Err(std::io::Error::other("Unknown cache key"));
    };
    fs::create_dir_all(dir)?;
    let mut temp = tempfile::NamedTempFile::new_in(dir)?;
    temp.write_all(data.as_bytes())?;
    temp.as_file().sync_all()?;
    temp.persist(path).map_err(|e| e.error)?;
    Ok(())
}

#[derive(Default)]
pub struct PageCache {}

#[qobject(Singleton)]
impl PageCache {
    #[qsignal]
    fn loaded(&mut self, key: String, data: String);

    #[qslot]
    fn load(&mut self, key: String) {
        let handle = self.get_thread_handle();
        queue(move || {
            let data = root().map(|dir| read(&dir, &key)).unwrap_or_default();
            handle.invoke_mut(move |cache| cache.loaded(key, data));
        });
    }

    #[qslot]
    fn save(&mut self, key: String, data: String) {
        queue(move || {
            if let Some(dir) = root()
                && let Err(e) = write(&dir, &key, &data)
            {
                eprintln!("page cache {key}: {e}");
            }
        });
    }

    /// Wait for queued writes; call before the process exits.
    #[qslot]
    fn flush(&self) {
        let (done, wait) = mpsc::channel();
        queue(move || {
            let _ = done.send(());
        });
        let _ = wait.recv();
    }

    /// Bytes used by the page files.
    #[qslot]
    fn size(&self) -> f64 {
        let Some(dir) = root() else { return 0.0 };
        KEYS.iter()
            .filter_map(|key| file(&dir, key)?.metadata().ok())
            .map(|m| m.len())
            .sum::<u64>() as f64
    }

    #[qslot]
    fn clear(&mut self) {
        queue(|| {
            if let Some(dir) = root() {
                for key in KEYS {
                    let _ = file(&dir, key).map(fs::remove_file);
                }
            }
        });
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn round_trip_rejects_unknown_keys_and_corruption() {
        let dir = tempfile::tempdir().unwrap();
        assert_eq!(read(dir.path(), "neat"), "");
        write(dir.path(), "neat", "{\"a\":1}").unwrap();
        write(dir.path(), "neat", "{\"a\":2}").unwrap();
        assert_eq!(read(dir.path(), "neat"), "{\"a\":2}");
        assert!(write(dir.path(), "../neat", "{}").is_err());
        assert_eq!(read(dir.path(), "../neat"), "");
        fs::write(dir.path().join("neat.json"), "{\"a\":").unwrap();
        assert_eq!(read(dir.path(), "neat"), "");
        assert_eq!(fs::read_dir(dir.path()).unwrap().count(), 1);
    }
}
