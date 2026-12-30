use crate::be::utils::files::{canonical, local_path, scan_folders_with_cancel};
use serde::Serialize;
use serde_json::{Value, json};
use std::{
    collections::BTreeMap,
    fs::{self, File},
    io::{self, Read},
    path::{MAIN_SEPARATOR, Path, PathBuf},
    sync::atomic::{AtomicBool, Ordering},
};

pub(super) const CHANGED: &str = "File changed during review. Scan again.";

#[derive(Clone, Copy, PartialEq)]
pub(super) enum Mode {
    Quick,
    Inspect,
    Review,
}

#[derive(Serialize)]
pub(super) struct Record {
    url: String,
    pub size: u64,
    mtime: u64,
    #[serde(skip)]
    pub meta: fs::Metadata,
}

#[derive(Serialize)]
pub(super) struct Entry {
    pub path: String,
    pub records: Vec<Option<Box<Record>>>,
    pub newest: usize,
    missing: bool,
}

pub(super) struct Root {
    pub path: PathBuf,
    pub meta: fs::Metadata,
}

#[derive(Default, Serialize)]
pub(super) struct Summary {
    files: usize,
    bytes: u64,
    differences: usize,
    missing: usize,
    conflicts: usize,
    examples: Vec<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub entries: Option<Vec<Entry>>,
    #[serde(skip)]
    pub roots: Vec<Root>,
}

pub(super) fn check(cancel: &AtomicBool) -> io::Result<()> {
    if cancel.load(Ordering::Relaxed) {
        return Err(io::ErrorKind::Interrupted.into());
    }
    Ok(())
}

fn equal(a: &Path, b: &Path, size: u64, cancel: &AtomicBool) -> io::Result<bool> {
    let (mut a, mut b) = (File::open(a)?, File::open(b)?);
    let (mut left, mut right) = ([0; 32768], [0; 32768]);
    let mut remaining = size;
    while remaining > 0 {
        check(cancel)?;
        let n = remaining.min(left.len() as u64) as usize;
        a.read_exact(&mut left[..n])?;
        b.read_exact(&mut right[..n])?;
        if left[..n] != right[..n] {
            return Ok(false);
        }
        remaining -= n as u64;
    }
    Ok(a.read(&mut left)? == 0 && b.read(&mut right)? == 0)
}

pub(super) fn compare(
    roots: &[String],
    cancel: &AtomicBool,
    mode: Mode,
    mut progress: impl FnMut(Value),
) -> io::Result<Summary> {
    if roots.len() < 2 {
        return Err(io::Error::other("Choose at least two locations."));
    }
    let mut paths: Vec<Root> = Vec::new();
    for url in roots {
        check(cancel)?;
        let original = local_path(url)?;
        let path = canonical(&original)?;
        #[cfg(unix)]
        if mode == Mode::Review && original != path {
            return Err(io::Error::other("Choose folders without symlinks."));
        }
        let meta = fs::symlink_metadata(&path)?;
        if !meta.is_dir() {
            return Err(io::Error::other("Choose folders, not individual files."));
        }
        if paths
            .iter()
            .any(|p| path.starts_with(&p.path) || p.path.starts_with(&path))
        {
            return Err(io::Error::other(
                "Choose distinct locations that do not contain each other.",
            ));
        }
        paths.push(Root { path, meta });
    }
    // Count each relative file once, even if it exists in several locations.
    struct CopyInfo {
        path: PathBuf,
        size: u64,
        index: usize,
        record: Option<Box<Record>>,
    }
    let mut groups = BTreeMap::<PathBuf, Vec<CopyInfo>>::new();
    for (index, (url, root)) in roots.iter().zip(&paths).enumerate() {
        progress(json!({"index": index}));
        let scan = scan_folders_with_cancel(std::slice::from_ref(url), true, cancel);
        check(cancel)?;
        if let Some(message) = scan.error {
            return Err(io::Error::other(message));
        }
        progress(
            json!({"index": index, "files": scan.files.len(), "bytes": scan.files.iter().map(|f| f.size).sum::<u64>()}),
        );
        if mode == Mode::Quick {
            continue;
        }
        for file in scan.files {
            check(cancel)?;
            let path = local_path(&file.url)?;
            let relative = path
                .strip_prefix(&root.path)
                .map_err(io::Error::other)?
                .to_owned();
            let record = if mode == Mode::Review {
                let meta = fs::symlink_metadata(&path)?;
                let mtime = meta
                    .modified()?
                    .duration_since(std::time::UNIX_EPOCH)
                    .map_or(0, |d| d.as_millis() as u64);
                if !meta.is_file() || meta.len() != file.size || mtime != file.mtime {
                    return Err(io::Error::other(CHANGED));
                }
                Some(Box::new(Record {
                    url: file.url,
                    size: file.size,
                    mtime,
                    meta,
                }))
            } else {
                None
            };
            groups.entry(relative).or_default().push(CopyInfo {
                path,
                size: file.size,
                index,
                record,
            });
        }
    }
    let mut result = Summary {
        files: groups.len(),
        entries: (mode == Mode::Review).then(Vec::new),
        roots: paths,
        ..Default::default()
    };
    let mut last_update = std::time::Instant::now();
    for (done, (name, copies)) in groups.into_iter().enumerate() {
        if done == 0 || last_update.elapsed().as_millis() >= 80 {
            progress(json!({"done":done, "total":result.files}));
            last_update = std::time::Instant::now();
        }
        check(cancel)?;
        let first = &copies[0];
        result.bytes += first.size;
        let mut different = copies.len() != roots.len();
        if !different {
            for copy in &copies[1..] {
                if copy.size != first.size || !equal(&first.path, &copy.path, first.size, cancel)? {
                    different = true;
                    break;
                }
            }
        }
        if different {
            result.differences += 1;
            if copies.len() < roots.len() {
                result.missing += 1;
            } else {
                result.conflicts += 1;
            }
            if result.examples.len() < 100 {
                result
                    .examples
                    .push(name.to_string_lossy().replace(MAIN_SEPARATOR, "/"));
            }
            if let Some(entries) = &mut result.entries {
                let path = name
                    .into_os_string()
                    .into_string()
                    .map_err(|_| io::Error::other("Review requires UTF-8 paths."))?;
                // QML splits on "/" on every OS.
                let path = path.replace(MAIN_SEPARATOR, "/");
                let missing = copies.len() < roots.len();
                let mut records: Vec<_> = (0..roots.len()).map(|_| None).collect();
                let mut newest = copies[0].index;
                let mut latest = None;
                for copy in copies {
                    let record = copy.record.expect("review records");
                    let modified = record.meta.modified()?;
                    if Some(modified) > latest {
                        latest = Some(modified);
                        newest = copy.index;
                    }
                    records[copy.index] = Some(record);
                }
                entries.push(Entry {
                    path,
                    records,
                    newest,
                    missing,
                });
            }
        }
    }
    Ok(result)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn compares_by_relative_path_and_contents() {
        let dir = std::env::temp_dir().join(format!("fartools-sync-{}", std::process::id()));
        fs::create_dir(&dir).unwrap();
        let mut roots = vec![];
        for name in ["one", "two"] {
            let path = dir.join(name);
            fs::create_dir_all(path.join("nested")).unwrap();
            fs::write(path.join("nested/file"), "abc").unwrap();
            roots.push(url::Url::from_directory_path(path).unwrap().to_string());
        }
        let flag = AtomicBool::new(false);
        let first = compare(&roots, &flag, Mode::Inspect, |_| {}).unwrap();
        assert_eq!(
            serde_json::to_value(&first).unwrap(),
            json!({"files":1,"bytes":3,"differences":0,"missing":0,"conflicts":0,"examples":[]})
        );
        assert_eq!((first.bytes, first.files, first.differences), (3, 1, 0));
        fs::write(dir.join("two/nested/file"), "xyz").unwrap();
        fs::write(dir.join("one/extra"), "").unwrap();
        let mut rows = vec![];
        compare(&roots, &flag, Mode::Quick, |row| rows.push(row)).unwrap();
        assert_eq!(rows[1], json!({"index":0,"files":2,"bytes":3}));
        assert_eq!(rows[3], json!({"index":1,"files":1,"bytes":3}));
        let result = compare(&roots, &flag, Mode::Inspect, |_| {}).unwrap();
        assert_eq!(
            (result.differences, result.missing, result.conflicts),
            (2, 1, 1)
        );
        roots.push(roots[0].clone());
        assert!(compare(&roots, &flag, Mode::Inspect, |_| {}).is_err());
        flag.store(true, Ordering::Relaxed);
        assert!(compare(&roots[..2], &flag, Mode::Inspect, |_| {}).is_err());
        fs::remove_dir_all(dir).unwrap();
    }
}
