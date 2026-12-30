#[cfg(test)]
mod tests;

use crate::be::utils::files::local_path;
use qtbridge::{QmlObject, qobject};
use serde::Serialize;
use std::{
    collections::HashSet,
    fs, io,
    path::Path,
    sync::{
        Arc,
        atomic::{AtomicBool, Ordering},
    },
    time::{Duration, Instant},
};
use url::Url;

#[derive(Serialize)]
struct Entry {
    url: String,
    name: String,
    ext: String,
    dir: bool,
    size: u64,
}

#[derive(Default, Serialize)]
struct Report {
    /// Immediate children, largest first.
    items: Vec<Entry>,
    skipped: usize,
    error: Option<String>,
}

impl Report {
    fn skip(&mut self, path: &Path, error: io::Error) {
        self.skipped += 1;
        self.error
            .get_or_insert_with(|| format!("{}: {error}", path.display()));
    }
}

/// Allocated bytes, so sparse files do not dwarf real ones. Hard links count once.
#[cfg(unix)]
fn disk_size(meta: &fs::Metadata, links: &mut HashSet<(u64, u64)>) -> u64 {
    use std::os::unix::fs::MetadataExt;
    if meta.nlink() > 1 && !links.insert((meta.dev(), meta.ino())) {
        return 0;
    }
    meta.blocks() * 512
}

// ponytail: logical size on Windows; use GetCompressedFileSizeW if sparse files matter there.
#[cfg(not(unix))]
fn disk_size(meta: &fs::Metadata, _: &mut HashSet<(u64, u64)>) -> u64 {
    meta.len()
}

/// `None` when cancelled. Symlinks are never followed.
/// `progress(done, total)` runs before the first child and after each one.
// ponytail: one step per child, so a huge folder holds the bar; count bytes against the drive if that matters.
/// A non-empty `only` is measured instead of the folder's children.
fn measure(
    folder: &str,
    only: &[String],
    cancel: &AtomicBool,
    mut progress: impl FnMut(usize, usize),
) -> Option<Report> {
    let mut report = Report::default();
    let root = match local_path(folder) {
        Ok(path) => path,
        Err(e) => {
            report.skip(Path::new(folder), e);
            return Some(report);
        }
    };
    let children: io::Result<Vec<_>> = if only.is_empty() {
        fs::read_dir(&root).map(|dir| dir.map(|c| c.map(|c| c.path())).collect())
    } else {
        Ok(only.iter().map(|url| local_path(url)).collect())
    };
    let children = match children {
        Ok(children) => children,
        Err(e) => {
            report.skip(&root, e);
            return Some(report);
        }
    };
    let mut links = HashSet::new();

    let total = children.len();
    for (done, child) in children.into_iter().enumerate() {
        progress(done, total);
        let (path, meta) = match child.and_then(|c| fs::symlink_metadata(&c).map(|m| (c, m))) {
            Ok(pair) => pair,
            Err(e) => {
                report.skip(&root, e);
                continue;
            }
        };
        if !meta.is_dir() && !meta.is_file() {
            continue;
        }
        let Ok(url) = Url::from_file_path(&path) else {
            report.skip(&path, io::Error::other("Invalid file URL"));
            continue;
        };
        let mut size = 0;
        let mut stack = Vec::new();
        if meta.is_dir() {
            stack.push(path.clone());
        } else {
            size = disk_size(&meta, &mut links);
        }
        while let Some(dir) = stack.pop() {
            let entries = match fs::read_dir(&dir) {
                Ok(entries) => entries,
                Err(e) => {
                    report.skip(&dir, e);
                    continue;
                }
            };
            for entry in entries {
                if cancel.load(Ordering::Relaxed) {
                    return None;
                }
                match entry.and_then(|e| e.metadata().map(|m| (e, m))) {
                    Ok((e, m)) if m.is_dir() => stack.push(e.path()),
                    Ok((_, m)) if m.is_file() => size += disk_size(&m, &mut links),
                    Ok(_) => {}
                    Err(e) => report.skip(&dir, e),
                }
            }
        }
        report.items.push(Entry {
            url: url.into(),
            name: path
                .file_name()
                .unwrap_or_default()
                .to_string_lossy()
                .into_owned(),
            ext: path
                .extension()
                .unwrap_or_default()
                .to_string_lossy()
                .to_lowercase(),
            dir: meta.is_dir(),
            size,
        });
    }
    if cancel.load(Ordering::Relaxed) {
        return None;
    }
    progress(total, total);
    report
        .items
        .sort_by(|a, b| b.size.cmp(&a.size).then_with(|| a.name.cmp(&b.name)));
    Some(report)
}

#[derive(Default)]
pub struct SpaceTools {
    cancel_flag: Arc<AtomicBool>,
}

#[qobject(Singleton)]
impl SpaceTools {
    #[qsignal]
    fn scanned(&mut self, folder: String, report: String);

    #[qsignal]
    fn progress(&mut self, folder: String, done: i32, total: i32);

    /// Replaces any scan still running.
    #[qslot]
    fn scan(&mut self, folder: String, only: String) {
        self.cancel();
        self.cancel_flag = Arc::default();
        let cancel = self.cancel_flag.clone();
        let handle = self.get_thread_handle();
        std::thread::spawn(move || {
            let only: Vec<String> = serde_json::from_str(&only).unwrap_or_default();
            let mut sent: Option<Instant> = None;
            let progress = |done: usize, total: usize| {
                // A folder of many small files would otherwise flood the event loop.
                if done < total && sent.is_some_and(|at| at.elapsed() < Duration::from_millis(100))
                {
                    return;
                }
                sent = Some(Instant::now());
                let (folder, cancelled) = (folder.clone(), cancel.clone());
                handle.invoke_mut(move |tools| {
                    if !cancelled.load(Ordering::Relaxed) {
                        tools.progress(folder, done as i32, total as i32);
                    }
                });
            };
            if let Some(report) = measure(&folder, &only, &cancel, progress) {
                let report = serde_json::to_string(&report).unwrap();
                handle.invoke_mut(move |tools| {
                    if !cancel.load(Ordering::Relaxed) {
                        tools.scanned(folder, report);
                    }
                });
            }
        });
    }

    #[qslot]
    fn cancel(&mut self) {
        self.cancel_flag.store(true, Ordering::Relaxed);
    }
}
