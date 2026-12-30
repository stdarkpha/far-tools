use super::compare::{CHANGED, Entry, Mode, Record, Root, Summary, check, compare};
use crate::be::utils::files::canonical;
use serde::Deserialize;
use serde_json::{Value, json};
#[cfg(unix)]
use std::os::unix::fs::{MetadataExt, OpenOptionsExt};
use std::{
    collections::{HashMap, HashSet},
    fs::{self, File, Metadata},
    io::{self, Read, Write},
    path::{Component, Path, PathBuf},
    sync::atomic::{AtomicBool, AtomicU64, Ordering},
    time::Instant,
};

#[derive(Deserialize)]
#[serde(rename_all = "lowercase")]
enum Action {
    Sync,
    Remove,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Request {
    action: Action,
    paths: Vec<String>,
    source: i32,
    target: i32,
    missing_only: bool,
    /// Locations and records of a saved review, to rebuild a snapshot no longer held.
    #[serde(default)]
    folders: Vec<String>,
    #[serde(default)]
    expect: HashMap<String, Value>,
}

const STALE: &str = "Location or file changed. Review again.";

fn stale() -> io::Error {
    io::Error::other(STALE)
}

/// The failure means the disk no longer matches what was reviewed.
pub(super) fn is_stale(error: &io::Error) -> bool {
    let message = error.to_string();
    error.kind() == io::ErrorKind::NotFound || message.ends_with(STALE) || message == CHANGED
}

fn same(a: &Metadata, b: &Metadata) -> bool {
    #[cfg(unix)]
    {
        (a.dev(), a.ino()) == (b.dev(), b.ino())
    }
    #[cfg(not(unix))]
    {
        a.created().ok() == b.created().ok()
    }
}

fn verify(meta: &Metadata, expected: &Record) -> io::Result<()> {
    let old = &expected.meta;
    #[cfg(unix)]
    if (old.ctime(), old.ctime_nsec()) != (meta.ctime(), meta.ctime_nsec()) {
        return Err(stale());
    }
    if !meta.is_file()
        || !same(meta, old)
        || meta.len() != expected.size
        || meta.modified()? != old.modified()?
    {
        return Err(stale());
    }
    Ok(())
}

// Keep the parent open on Linux so a substituted symlink cannot redirect a write or cleanup.
struct Location {
    path: PathBuf,
    #[cfg(target_os = "linux")]
    _parent: File,
}

fn locate(root: &Root, entry: &Entry, index: usize, create: bool) -> io::Result<Option<Location>> {
    let relative = Path::new(&entry.path);
    let expected = entry.records[index].as_ref();
    let mut dir = root.path.clone();
    if canonical(&dir)? != dir {
        return Err(stale());
    }
    let mut meta = fs::symlink_metadata(&dir)?;
    if !same(&meta, &root.meta) {
        return Err(stale());
    }
    let mut parts = relative.components().peekable();
    #[cfg(target_os = "linux")]
    let mut previous = None;
    loop {
        if !meta.is_dir() {
            return Err(stale());
        }
        #[cfg(target_os = "linux")]
        let parent = {
            use std::os::fd::AsRawFd;
            let file = File::open(&dir)?;
            drop(previous.take());
            if !same(&file.metadata()?, &meta) {
                return Err(stale());
            }
            dir = PathBuf::from(format!("/proc/self/fd/{}", file.as_raw_fd()));
            file
        };
        let Some(Component::Normal(name)) = parts.next() else {
            return Err(stale());
        };
        dir.push(name);
        let last = parts.peek().is_none();
        let current = match fs::symlink_metadata(&dir) {
            Ok(m) => Some(m),
            Err(e) if e.kind() == io::ErrorKind::NotFound => None,
            Err(e) => return Err(e),
        };
        if last {
            match (current, expected) {
                (Some(m), Some(record)) => verify(&m, record)?,
                (None, None) => (),
                _ => return Err(stale()),
            }
            return Ok(Some(Location {
                path: dir,
                #[cfg(target_os = "linux")]
                _parent: parent,
            }));
        }
        meta = match current {
            Some(m) => m,
            None if expected.is_some() => return Err(stale()),
            None if !create => return Ok(None),
            None => {
                fs::create_dir(&dir)?;
                fs::symlink_metadata(&dir)?
            }
        };
        #[cfg(target_os = "linux")]
        {
            previous = Some(parent);
        }
    }
}

struct Stage {
    path: PathBuf,
    file: File,
}

impl Stage {
    fn is_current(&self) -> io::Result<bool> {
        Ok(same(
            &self.file.metadata()?,
            &fs::symlink_metadata(&self.path)?,
        ))
    }
}

impl Drop for Stage {
    fn drop(&mut self) {
        if self.is_current().unwrap_or(false) {
            let _ = fs::remove_file(&self.path);
        }
    }
}

struct Change<'a> {
    entry: &'a Entry,
    source: Option<usize>,
    target: usize,
}

impl Change<'_> {
    fn run(
        &self,
        roots: &[Root],
        cancel: &AtomicBool,
        mut advance: impl FnMut(u64),
    ) -> io::Result<()> {
        let Self {
            entry,
            source,
            target,
        } = *self;
        let destination = || locate(&roots[target], entry, target, true)?.ok_or_else(stale);
        let Some(index) = source else {
            let dest = destination()?;
            check(cancel)?;
            return fs::remove_file(&dest.path);
        };
        let record = entry.records[index].as_ref().ok_or_else(stale)?;
        let src = locate(&roots[index], entry, index, false)?.ok_or_else(stale)?;
        let mut input = File::open(&src.path)?;
        verify(&input.metadata()?, record)?;
        let dest = destination()?;
        static NEXT: AtomicU64 = AtomicU64::new(0);
        let path = dest.path.with_file_name(format!(
            ".fartools-{}-{}.tmp",
            std::process::id(),
            NEXT.fetch_add(1, Ordering::Relaxed)
        ));
        let mut options = File::options();
        options.write(true).create_new(true);
        #[cfg(unix)]
        options.mode(0o600);
        check(cancel)?;
        let mut stage = Stage {
            file: options.open(&path)?,
            path,
        };
        let output = &mut stage.file;
        let mut buffer = [0; 65536];
        let mut remaining = record.size;
        while remaining > 0 {
            check(cancel)?;
            let n = remaining.min(buffer.len() as u64) as usize;
            input.read_exact(&mut buffer[..n])?;
            output.write_all(&buffer[..n])?;
            remaining -= n as u64;
            advance(n as u64);
        }
        output.set_modified(record.meta.modified()?)?;
        output.sync_all()?;
        locate(&roots[index], entry, index, false)?;
        let fresh = locate(&roots[target], entry, target, false)?.ok_or_else(stale)?;
        if !same(
            &fs::metadata(fresh.path.parent().unwrap())?,
            &fs::metadata(dest.path.parent().unwrap())?,
        ) || !stage.is_current()?
        {
            return Err(stale());
        }
        check(cancel)?;
        if entry.records[target].is_none() {
            // Never clobber a newly arrived file.
            fs::hard_link(&stage.path, &dest.path)
        } else {
            fs::rename(&stage.path, &dest.path)
        }
    }
}

pub(super) fn apply(
    snapshot: Option<&Summary>,
    input: &str,
    cancel: &AtomicBool,
    mut progress: impl FnMut(Value),
) -> io::Result<()> {
    let req: Request = serde_json::from_str(input)?;
    let rebuilt;
    let snapshot = match snapshot {
        None if !req.folders.is_empty() => {
            rebuilt = compare(&req.folders, cancel, Mode::Review, |_| {})?;
            // Including absences: a file that arrived since must not be overwritten.
            let fresh: HashMap<_, _> = rebuilt
                .entries
                .iter()
                .flatten()
                .map(|e| (e.path.as_str(), &e.records))
                .collect();
            if req.paths.iter().any(|path| {
                fresh.get(path.as_str()).map(|r| json!(r)) != req.expect.get(path).cloned()
            }) {
                return Err(stale());
            }
            Some(&rebuilt)
        }
        held => held,
    };
    let Some(Summary {
        entries: Some(entries),
        roots,
        ..
    }) = snapshot
    else {
        return Err(io::Error::other("Review folders before applying changes."));
    };
    if req.paths.is_empty()
        || [req.source, req.target]
            .iter()
            .any(|&i| i < -1 || i >= roots.len() as i32)
    {
        return Err(io::Error::other("Invalid selection."));
    }
    let entries: HashMap<_, _> = entries.iter().map(|e| (e.path.as_str(), e)).collect();
    let mut seen = HashSet::new();
    let mut changes = Vec::new();
    let mut total_bytes = 0u64;
    for path in &req.paths {
        check(cancel)?;
        let entry = *entries
            .get(path.as_str())
            .filter(|_| seen.insert(path))
            .ok_or_else(|| io::Error::other("Unreviewed or duplicate path."))?;
        let source = match req.action {
            Action::Remove => None,
            Action::Sync => {
                let i = usize::try_from(req.source).unwrap_or(entry.newest);
                if entry.records[i].is_none() {
                    return Err(io::Error::other(format!("Missing source: {path}")));
                }
                Some(i)
            }
        };
        for (target, root) in roots.iter().enumerate() {
            locate(root, entry, target, false)
                .map_err(|e| io::Error::new(e.kind(), format!("{path}: {e}")))?;
            if req.target != -1 && req.target != target as i32 {
                continue;
            }
            let exists = entry.records[target].is_some();
            if let Some(i) = source {
                if target == i || (req.missing_only && exists) {
                    continue;
                }
                total_bytes = total_bytes
                    .checked_add(entry.records[i].as_ref().unwrap().size)
                    .ok_or_else(|| io::Error::other("Selection too large."))?;
            } else if !exists {
                continue;
            }
            changes.push(Change {
                entry,
                source,
                target,
            });
        }
    }
    let total = changes.len();
    if total == 0 {
        progress(json!({"done":0,"total":0,"bytes":0,"totalBytes":0,"path":""}));
    }
    let mut bytes = 0;
    let mut last = Instant::now();
    for (done, change) in changes.iter().enumerate() {
        check(cancel)?;
        let path = &change.entry.path;
        let mut emit = |done: usize, bytes: u64| {
            progress(
                json!({"done":done,"total":total,"bytes":bytes,"totalBytes":total_bytes,"path":path}),
            )
        };
        if done == 0 {
            emit(0, bytes);
            check(cancel)?;
        }
        change
            .run(roots, cancel, |n| {
                bytes += n;
                if last.elapsed().as_millis() >= 80 {
                    emit(done, bytes);
                    last = Instant::now();
                }
            })
            .map_err(|e| io::Error::new(e.kind(), format!("{path}: {e}")))?;
        if done + 1 == total || last.elapsed().as_millis() >= 80 {
            emit(done + 1, bytes);
            last = Instant::now();
        }
    }
    Ok(())
}
