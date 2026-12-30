//! Debug-only QML hot reload. `Main.qml` (the window) polls `Dev.poll()`.
//! On change, `src/qml` is copied to a fresh temp dir (so Qt's component cache
//! never serves stale files) and `App.qml` from that copy is swapped in
//! *inside the existing window*. Release builds: `poll()` is always "".
//! ponytail: mtime polling; switch to `notify` if the scan ever shows up in profiles.

use qtbridge::qobject;

#[derive(Default)]
pub struct Dev {
    stamp: u128,
    generation: u32,
}

#[qobject(Singleton)]
impl Dev {
    #[qslot]
    fn enabled(&self) -> bool {
        cfg!(debug_assertions)
    }

    /// "" when nothing changed, else the file:// URL of a fresh App.qml copy.
    #[qslot]
    fn poll(&mut self) -> String {
        reload(&mut self.stamp, &mut self.generation)
    }
}

#[cfg(not(debug_assertions))]
fn reload(_: &mut u128, _: &mut u32) -> String {
    String::new()
}

#[cfg(debug_assertions)]
fn reload(stamp: &mut u128, generation: &mut u32) -> String {
    use std::{fs, io, path::Path, time::UNIX_EPOCH};

    const SRC: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/src/qml");

    fn scan(dir: &Path, newest: &mut u128, count: &mut u128) -> io::Result<()> {
        for e in fs::read_dir(dir)? {
            let e = e?;
            let m = e.metadata()?;
            if m.is_dir() {
                scan(&e.path(), newest, count)?;
            } else {
                let t = m.modified()?.duration_since(UNIX_EPOCH).unwrap_or_default();
                *newest = (*newest).max(t.as_nanos());
                *count += 1;
            }
        }
        Ok(())
    }

    fn copy(from: &Path, to: &Path) -> io::Result<()> {
        fs::create_dir_all(to)?;
        for e in fs::read_dir(from)? {
            let e = e?;
            let dst = to.join(e.file_name());
            if e.metadata()?.is_dir() {
                copy(&e.path(), &dst)?;
            } else {
                fs::copy(e.path(), dst)?;
            }
        }
        Ok(())
    }

    let (mut newest, mut count) = (0u128, 0u128);
    if scan(Path::new(SRC), &mut newest, &mut count).is_err() {
        return String::new();
    }
    let s = newest * 1024 + count;
    if s == *stamp {
        return String::new();
    }
    *stamp = s;
    *generation += 1;

    let root = std::env::temp_dir().join(format!("fartools-qml-{}", std::process::id()));
    let dst = root.join(generation.to_string());
    if let Err(e) = copy(Path::new(SRC), &dst) {
        eprintln!("hot reload: copy failed: {e}");
        return String::new();
    }
    if *generation > 2 {
        let _ = fs::remove_dir_all(root.join((*generation - 2).to_string()));
    }
    eprintln!("hot reload: generation {generation}");
    format!("file://{}/App.qml", dst.display())
}
