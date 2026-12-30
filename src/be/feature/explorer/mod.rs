mod changes;
#[cfg(test)]
mod tests;

use crate::be::utils::files::{Listed, canonical, local_path, unchanged};
use qtbridge::{QmlObject, qobject};
use serde::{Deserialize, Serialize};
use serde_json::json;
use std::{
    collections::BTreeMap,
    fs::{self, File, Metadata},
    io::{self, Read},
    path::{Component, Path, PathBuf},
    sync::{
        Arc, Mutex,
        atomic::{AtomicBool, Ordering},
    },
    time::UNIX_EPOCH,
};
use url::Url;
use xxhash_rust::xxh3::Xxh3;

#[derive(Default)]
pub struct ExplorerTools {
    cancelled: Arc<AtomicBool>,
    worker: Arc<Mutex<()>>,
}

#[qobject(Singleton)]
impl ExplorerTools {
    #[qsignal]
    fn finished(&mut self, report: String);

    #[qslot]
    fn cancel(&mut self) {
        self.cancelled.store(true, Ordering::Relaxed);
    }

    #[qslot]
    fn run(&mut self, request: String) {
        self.cancel();
        self.cancelled = Arc::default();
        let flag = self.cancelled.clone();
        let worker = self.worker.clone();
        let handle = self.get_thread_handle();
        std::thread::spawn(move || {
            // A refresh must not see a cancelled transfer's temporary files.
            let _guard = worker.lock().unwrap_or_else(|e| e.into_inner());
            if check(&flag).is_err() {
                return;
            }
            let report = execute(&request, &flag)
                .unwrap_or_else(|e| json!({"error": e.to_string()}).to_string());
            handle.invoke_mut(move |tools| {
                if check(&flag).is_ok() {
                    tools.finished(report);
                }
            });
        });
    }
}

#[derive(Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
enum Action {
    List,
    Mkdir,
    Copy,
    Cut,
    Import,
    Remove,
}

#[derive(Deserialize)]
struct Request {
    roots: Vec<String>,
    folder: String,
    action: Action,
    #[serde(default)]
    paths: Vec<String>,
    #[serde(default)]
    expect: Vec<Listed>,
    #[serde(default)]
    hash: bool,
}

fn check(flag: &AtomicBool) -> io::Result<()> {
    if flag.load(Ordering::Relaxed) {
        return Err(io::Error::other("Cancelled"));
    }
    Ok(())
}

fn relative(path: &str) -> io::Result<&Path> {
    if path.contains(['\\', '\0', ':'])
        || path
            .split('/')
            .any(|part| part.is_empty() || part == "." || part == "..")
        || !Path::new(path)
            .components()
            .all(|c| matches!(c, Component::Normal(_)))
    {
        return Err(io::Error::other(format!("Invalid relative path: {path}")));
    }
    Ok(Path::new(path))
}

fn location(url: &str) -> io::Result<PathBuf> {
    // URL parsing normalizes dot segments before local_path can see them.
    if url.trim() != url
        || url.chars().any(char::is_control)
        || url.contains(['?', '#', '\\'])
        || url.split('/').any(|part| {
            matches!(
                part.replace("%2e", ".").replace("%2E", ".").as_str(),
                "." | ".."
            )
        })
    {
        return Err(io::Error::other("Invalid file URL"));
    }
    let path = local_path(url)?;
    if path.components().any(|c| matches!(c, Component::ParentDir)) {
        return Err(io::Error::other("Invalid file path"));
    }
    inspect(&path)?
        .ok_or_else(|| io::Error::other(format!("Missing location: {}", path.display())))?;
    let canonical = canonical(&path)?;
    #[cfg(unix)]
    if canonical != path {
        return Err(io::Error::other("Symlinks are not supported"));
    }
    Ok(canonical)
}

fn overlaps(a: &Path, b: &Path) -> bool {
    a.starts_with(b) || b.starts_with(a)
}

// Check each ancestor, not just the leaf. A missing binding-relative path is normal.
fn inspect(path: &Path) -> io::Result<Option<Metadata>> {
    let mut current = PathBuf::new();
    let mut result = None;
    for component in path.components() {
        current.push(component);
        if matches!(component, Component::Prefix(_)) {
            continue;
        }
        match current.symlink_metadata() {
            Ok(m) if m.is_dir() || m.is_file() => result = Some(m),
            Ok(_) => {
                return Err(io::Error::other(format!(
                    "Symlink or special file: {}",
                    current.display()
                )));
            }
            Err(e) if e.kind() == io::ErrorKind::NotFound => return Ok(None),
            Err(e) => return Err(e),
        }
    }
    Ok(result)
}

fn execute(input: &str, flag: &AtomicBool) -> io::Result<String> {
    let req: Request = serde_json::from_str(input)?;
    if req.roots.is_empty() {
        return Err(io::Error::other("Choose at least one location"));
    }
    if !req.folder.is_empty() {
        relative(&req.folder)?;
    }
    let mut roots = Vec::<PathBuf>::new();
    for url in &req.roots {
        check(flag)?;
        let root = location(url)?;
        if !root.is_dir() || roots.iter().any(|p| overlaps(p, &root)) {
            return Err(io::Error::other("Choose distinct, non-overlapping folders"));
        }
        let folder = root.join(&req.folder);
        if inspect(&folder)?.is_some_and(|m| !m.is_dir()) {
            return Err(io::Error::other(format!(
                "Not a folder: {}",
                folder.display()
            )));
        }
        roots.push(root);
    }
    if req.action == Action::List {
        return list(&roots, &req, flag);
    }
    if !unchanged(&req.expect) {
        return Ok(json!({"stale": true}).to_string());
    }
    changes::apply(&roots, &req, flag)?;
    Ok("{}".into())
}

struct Version {
    source: usize,
    path: PathBuf,
    meta: Metadata,
}

fn newest(versions: &[Version]) -> &Version {
    versions
        .iter()
        .rev()
        .max_by_key(|v| v.meta.modified().ok())
        .unwrap()
}

fn stream(
    version: &Version,
    flag: &AtomicBool,
    mut consume: impl FnMut(&[u8]) -> io::Result<()>,
) -> io::Result<()> {
    version.verify()?;
    let mut input = File::open(&version.path)?;
    let mut buf = [0; 65536];
    let mut remaining = version.meta.len();
    while remaining > 0 {
        check(flag)?;
        let n = remaining.min(buf.len() as u64) as usize;
        input.read_exact(&mut buf[..n])?;
        consume(&buf[..n])?;
        remaining -= n as u64;
    }
    version.verify()
}

impl Version {
    fn verify(&self) -> io::Result<()> {
        let changed = || io::Error::other(format!("Source changed: {}", self.path.display()));
        let now = inspect(&self.path)?.ok_or_else(changed)?;
        #[cfg(unix)]
        {
            use std::os::unix::fs::MetadataExt;
            let old = &self.meta;
            // Removing another selected hard link changes ctime and link count.
            if (now.dev(), now.ino()) != (old.dev(), old.ino())
                || (now.nlink() == old.nlink()
                    && (now.ctime(), now.ctime_nsec()) != (old.ctime(), old.ctime_nsec()))
            {
                return Err(changed());
            }
        }
        if now.file_type() != self.meta.file_type()
            || now.len() != self.meta.len()
            || now.modified()? != self.meta.modified()?
        {
            return Err(changed());
        }
        Ok(())
    }
}

#[derive(Serialize)]
struct Entry {
    name: String,
    path: String,
    dir: bool,
    size: u64,
    mtime: u64,
    source: usize,
    urls: Vec<String>,
    hash: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    papers: Option<usize>,
}

// The icon only needs the first three distinct immediate files across all copies.
fn paper_count(versions: &[Version], flag: &AtomicBool) -> io::Result<usize> {
    let mut names = std::collections::HashSet::new();
    for version in versions {
        check(flag)?;
        let Ok(children) = fs::read_dir(&version.path) else {
            continue;
        };
        for child in children {
            check(flag)?;
            if let Ok(child) = child
                && child.file_type().is_ok_and(|kind| kind.is_file())
                && names.insert(child.file_name())
                && names.len() == 3
            {
                return Ok(3);
            }
        }
    }
    Ok(names.len())
}

fn list(roots: &[PathBuf], req: &Request, flag: &AtomicBool) -> io::Result<String> {
    let mut children = BTreeMap::<String, Vec<Version>>::new();
    for (source, root) in roots.iter().enumerate() {
        let folder = root.join(&req.folder);
        if inspect(&folder)?.is_none() {
            continue;
        }
        for item in fs::read_dir(folder)? {
            check(flag)?;
            let item = item?;
            let meta = item.metadata()?;
            if !meta.is_file() && !meta.is_dir() {
                continue;
            }
            let name = item
                .file_name()
                .into_string()
                .map_err(|_| io::Error::other("Invalid filename"))?;
            let versions = children.entry(name.clone()).or_default();
            if versions
                .first()
                .is_some_and(|v| v.meta.is_dir() != meta.is_dir())
            {
                return Err(io::Error::other(format!("File/folder collision: {name}")));
            }
            versions.push(Version {
                source,
                path: item.path(),
                meta,
            });
        }
    }
    let mut entries = Vec::new();
    for (name, versions) in children {
        check(flag)?;
        let v = newest(&versions);
        let dir = v.meta.is_dir();
        let mut hash = String::new();
        if req.hash && !dir {
            let mut hasher = Xxh3::new();
            stream(v, flag, |bytes| {
                hasher.update(bytes);
                Ok(())
            })?;
            hash = format!("{:016x}", hasher.digest());
        }
        let urls = versions
            .iter()
            .map(|v| {
                Url::from_file_path(&v.path)
                    .map(String::from)
                    .map_err(|_| io::Error::other("Invalid file URL"))
            })
            .collect::<io::Result<_>>()?;
        entries.push(Entry {
            path: if req.folder.is_empty() {
                name.clone()
            } else {
                format!("{}/{name}", req.folder)
            },
            name,
            dir,
            size: if dir { 0 } else { v.meta.len() },
            mtime: v
                .meta
                .modified()?
                .duration_since(UNIX_EPOCH)
                .unwrap_or_default()
                .as_millis() as u64,
            source: v.source,
            urls,
            hash,
            papers: dir.then(|| paper_count(&versions, flag)).transpose()?,
        });
    }
    Ok(json!({"entries": entries}).to_string())
}
