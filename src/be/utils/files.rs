use qtbridge::{QmlObject, qobject};
use serde::{Deserialize, Serialize};
use serde_json::json;
use std::{
    collections::HashSet,
    fs, io,
    path::{Path, PathBuf},
    process::Command,
    sync::{
        Arc,
        atomic::{AtomicBool, Ordering},
    },
    time::{SystemTime, UNIX_EPOCH},
};
use url::Url;

pub fn local_path(location: &str) -> io::Result<PathBuf> {
    Url::parse(location)
        .ok()
        .filter(|u| u.scheme() == "file")
        .and_then(|u| u.to_file_path().ok())
        .ok_or_else(|| io::Error::other("Expected a local file URL"))
}

/// `fs::canonicalize` in the form `local_path` gives. Windows canonicalizes to
/// `\\?\C:\…`, which never equals or prefixes the `C:\…` of a file URL.
pub fn canonical(path: impl AsRef<Path>) -> io::Result<PathBuf> {
    let path = fs::canonicalize(path)?;
    #[cfg(windows)]
    let path = Url::from_file_path(&path)
        .and_then(|url| url.to_file_path())
        .map_err(|()| io::Error::other(format!("Unsupported path: {}", path.display())))?;
    Ok(path)
}

#[derive(Serialize)]
pub struct ScannedFile {
    pub url: String,
    pub name: String,
    pub ext: String,
    pub size: u64,
    pub mtime: u64,
    pub created: u64,
    pub accessed: u64,
    /// Windows hidden attribute, own or of a folder below the root. Dotfiles are judged by name.
    pub hidden: bool,
}

#[cfg(windows)]
fn is_hidden(meta: &fs::Metadata) -> bool {
    use std::os::windows::fs::MetadataExt;
    meta.file_attributes() & 0x2 != 0 // FILE_ATTRIBUTE_HIDDEN
}
#[cfg(not(windows))]
fn is_hidden(_: &fs::Metadata) -> bool {
    false
}

pub(crate) fn unix_ms(time: io::Result<SystemTime>) -> u64 {
    time.ok()
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .map_or(0, |d| d.as_millis() as u64)
}

/// What a listing showed for one item: every copy, and the newest one's values.
#[derive(Deserialize, serde::Serialize)]
pub struct Listed {
    pub urls: Vec<String>,
    /// `None` for a folder.
    pub size: Option<u64>,
    pub mtime: u64,
}

/// False if anything listed is now missing, replaced or edited. Call before writing.
pub fn unchanged(listed: &[Listed]) -> bool {
    listed.iter().all(|item| {
        let found: io::Result<Vec<_>> = item
            .urls
            .iter()
            .map(|url| fs::symlink_metadata(local_path(url)?))
            .collect();
        found.is_ok_and(|found| {
            let mtime = |m: &fs::Metadata| unix_ms(m.modified());
            found.iter().all(|m| match item.size {
                Some(_) => m.is_file(),
                None => m.is_dir(),
            }) && found.iter().map(mtime).max() == Some(item.mtime)
                && item.size.is_none_or(|size| {
                    found
                        .iter()
                        .any(|m| mtime(m) == item.mtime && m.len() == size)
                })
        })
    })
}

#[derive(Default, Serialize)]
pub struct Scan {
    pub folders: Vec<String>,
    pub files: Vec<ScannedFile>,
    pub skipped: usize,
    pub error: Option<String>,
    pub cancelled: bool,
}

impl Scan {
    fn skip(&mut self, path: &Path, error: io::Error) {
        self.skipped += 1;
        self.error
            .get_or_insert_with(|| format!("{}: {error}", path.display()));
    }

    fn list(&mut self, file: &Path, meta: &fs::Metadata, hidden: bool) {
        let name = file
            .file_name()
            .unwrap_or_default()
            .to_string_lossy()
            .into_owned();
        if name == ".databank.db" || name.starts_with(".databank.db-") {
            return;
        }
        let Ok(url) = Url::from_file_path(file) else {
            self.skip(file, io::Error::other("Invalid file URL"));
            return;
        };
        self.files.push(ScannedFile {
            url: url.into(),
            name,
            ext: file
                .extension()
                .unwrap_or_default()
                .to_string_lossy()
                .to_lowercase(),
            size: meta.len(),
            mtime: unix_ms(meta.modified()),
            created: unix_ms(meta.created()),
            accessed: unix_ms(meta.accessed()),
            hidden: hidden || is_hidden(meta),
        });
    }
}

/// Drops URLs whose file or folder is gone.
pub fn existing(mut urls: Vec<String>) -> Vec<String> {
    urls.retain(|url| local_path(url).is_ok_and(|path| path.exists()));
    urls
}

/// Like `scan_folders_with_cancel`, but a root may be a file: only that file is
/// listed, while `folders` names its parent so a rescan shows the whole folder.
pub fn scan_selection(roots: &[String], deep: bool, cancel: &AtomicBool) -> Scan {
    let (files, folders): (Vec<_>, Vec<_>) = roots
        .iter()
        .cloned()
        .partition(|root| local_path(root).is_ok_and(|path| path.is_file()));
    let mut result = scan_folders_with_cancel(&folders, deep, cancel);
    let mut seen: HashSet<_> = result
        .files
        .iter()
        .filter_map(|f| local_path(&f.url).ok())
        .collect();
    for root in files {
        if cancel.load(Ordering::Relaxed) {
            result.cancelled = true;
            return result;
        }
        let found = local_path(&root).and_then(|path| {
            let parent = canonical(path.parent().unwrap_or(&path))?;
            let file = parent.join(path.file_name().unwrap_or_default());
            let meta = file.symlink_metadata()?;
            if !meta.is_file() {
                return Err(io::Error::other("Links are not followed"));
            }
            let folder = Url::from_file_path(&parent)
                .map_err(|()| io::Error::other("Invalid folder URL"))?;
            Ok((String::from(folder), file, meta))
        });
        match found {
            Ok((folder, file, meta)) => {
                if !result.folders.contains(&folder) {
                    result.folders.push(folder);
                }
                if seen.insert(file.clone()) {
                    result.list(&file, &meta, false);
                }
            }
            Err(e) => result.skip(Path::new(&root), e),
        }
    }
    result
}

// Iterative traversal avoids recursion limits and handles overlapping roots once.
#[cfg(test)]
pub fn scan_folders(roots: &[String], deep: bool) -> Scan {
    scan_folders_with_cancel(roots, deep, &AtomicBool::new(false))
}

pub fn scan_folders_with_cancel(roots: &[String], deep: bool, cancel: &AtomicBool) -> Scan {
    let mut result = Scan::default();
    let mut visited = HashSet::new();
    let mut selected = HashSet::new();
    for root in roots {
        if cancel.load(Ordering::Relaxed) {
            result.cancelled = true;
            return result;
        }
        let path = match local_path(root).and_then(canonical) {
            Ok(path) => path,
            Err(e) => {
                result.skip(Path::new(root), e);
                continue;
            }
        };
        if !selected.insert(path.clone()) {
            continue;
        }
        // A nested root still needs its own chip when its parent was scanned first.
        if visited.contains(&path) {
            result.folders.push(root.clone());
            continue;
        }
        let mut stack = vec![(path.clone(), false)];
        while let Some((dir, inside_hidden)) = stack.pop() {
            if cancel.load(Ordering::Relaxed) {
                result.cancelled = true;
                return result;
            }
            if visited.contains(&dir) {
                continue;
            }
            let entries = match fs::read_dir(&dir) {
                Ok(entries) => entries,
                Err(e) => {
                    result.skip(&dir, e);
                    continue;
                }
            };
            if dir == path {
                result.folders.push(root.clone());
            }
            visited.insert(dir.clone());
            for entry in entries {
                if cancel.load(Ordering::Relaxed) {
                    result.cancelled = true;
                    return result;
                }
                let entry = match entry {
                    Ok(e) => e,
                    Err(e) => {
                        result.skip(&dir, e);
                        continue;
                    }
                };
                let file = entry.path();
                let meta = match entry.metadata() {
                    Ok(m) => m,
                    Err(e) => {
                        result.skip(&file, e);
                        continue;
                    }
                };
                if deep && meta.is_dir() {
                    stack.push((file, inside_hidden || is_hidden(&meta)));
                    continue;
                }
                if !meta.is_file() {
                    continue;
                }
                result.list(&file, &meta, inside_hidden);
            }
        }
    }
    result
}

pub fn reveal_file(location: &str) -> io::Result<()> {
    let path = local_path(location)?;
    if !path.exists() {
        return Err(io::Error::other("File no longer exists"));
    }
    #[cfg(target_os = "windows")]
    let status = {
        use std::os::windows::process::CommandExt;
        // explorer.exe exits 1 even on success, so only launch failures count.
        Command::new("explorer.exe")
            .raw_arg("/select,")
            .arg(path)
            .spawn()?;
        std::process::ExitStatus::default()
    };
    #[cfg(target_os = "macos")]
    let status = Command::new("open").arg("-R").arg(path).status()?;
    #[cfg(all(unix, not(target_os = "macos")))]
    let status = {
        let lumen = Command::new("xdg-mime")
            .args(["query", "default", "inode/directory"])
            .output()
            .is_ok_and(|r| String::from_utf8_lossy(&r.stdout).trim() == "lucid.lumen.desktop");
        if lumen
            && Command::new("gtk-launch")
                .arg("lucid.lumen.desktop")
                .arg(&path)
                .status()
                .is_ok_and(|s| s.success())
        {
            return Ok(());
        }
        // FileManager1 accepts a GVariant array of URIs, not shell-quoted paths.
        let shown = Command::new("gdbus")
            .args([
                "call",
                "--session",
                "--dest",
                "org.freedesktop.FileManager1",
                "--object-path",
                "/org/freedesktop/FileManager1",
                "--method",
                "org.freedesktop.FileManager1.ShowItems",
                &json!([location]).to_string(),
                "''",
            ])
            .output();
        if shown.is_ok_and(|r| r.status.success()) {
            return Ok(());
        }
        Command::new("xdg-open")
            .arg(path.parent().unwrap())
            .status()?
    };
    if status.success() {
        Ok(())
    } else {
        Err(io::Error::other("Could not open the file manager"))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn canonical_paths_match_their_urls() {
        let dir = tempfile::tempdir().unwrap();
        let root = canonical(dir.path()).unwrap();
        fs::write(root.join("a"), "abc").unwrap();
        let scan = scan_folders(&[Url::from_file_path(&root).unwrap().into()], true);
        let file = local_path(&scan.files[0].url).unwrap();
        assert_eq!(file.strip_prefix(&root).unwrap(), Path::new("a"));
        assert_eq!(canonical(&file).unwrap(), file);
    }

    #[test]
    fn selection_lists_only_its_items_until_rescanned() {
        let dir = tempfile::tempdir().unwrap();
        let root = canonical(dir.path()).unwrap();
        fs::create_dir(root.join("sub")).unwrap();
        for name in ["a #1", "b", "other", "sub/c"] {
            fs::write(root.join(name), name).unwrap();
        }
        let url = |name: &str| String::from(Url::from_file_path(root.join(name)).unwrap());
        let names = |scan: &Scan| {
            let mut names: Vec<_> = scan.files.iter().map(|f| f.name.clone()).collect();
            names.sort();
            names
        };
        let flag = AtomicBool::new(false);
        let picked = [url("a #1"), url("b"), url("b"), url("sub"), url("sub/c")];
        let scan = scan_selection(&picked, true, &flag);
        assert_eq!(names(&scan), ["a #1", "b", "c"]);
        assert_eq!(scan.skipped, 0);
        let files = scan_selection(&picked[..2], false, &flag);
        assert_eq!(
            files.folders,
            [String::from(Url::from_file_path(&root).unwrap())]
        );
        let refreshed = scan_selection(&files.folders, false, &flag);
        assert_eq!(names(&refreshed), ["a #1", "b", "other"]);
        assert_eq!(existing(vec![url("b"), url("gone")]), [url("b")]);
    }

    #[test]
    fn detects_missing_and_changed_listings() {
        let dir = tempfile::tempdir().unwrap();
        let file = dir.path().join("a");
        fs::write(&file, "abc").unwrap();
        let listed = |path: &Path, size| {
            [Listed {
                urls: vec![Url::from_file_path(path).unwrap().into()],
                size,
                mtime: unix_ms(fs::metadata(path).unwrap().modified()),
            }]
        };
        let seen = listed(&file, Some(3));
        let folder = listed(dir.path(), None);
        assert!(unchanged(&seen) && unchanged(&folder) && unchanged(&[]));
        assert!(!unchanged(&listed(&file, None)));
        fs::write(&file, "abcd").unwrap();
        assert!(!unchanged(&seen));
        fs::remove_file(&file).unwrap();
        assert!(!unchanged(&seen));
    }
}

#[derive(Default)]
pub struct FileTools {
    cancel_flag: Arc<AtomicBool>,
}

#[qobject(Singleton)]
impl FileTools {
    #[qsignal]
    fn scanned(&mut self, report: String);
    #[qsignal]
    fn failed(&mut self, message: String);

    #[qslot]
    fn scan(&mut self, folders: String, deep: bool) {
        self.cancel_flag.store(true, Ordering::Relaxed);
        self.cancel_flag = Arc::default();
        let cancel = self.cancel_flag.clone();
        let handle = self.get_thread_handle();
        std::thread::spawn(move || {
            let roots = serde_json::from_str::<Vec<String>>(&folders).unwrap_or_default();
            let report = serde_json::to_string(&scan_selection(&roots, deep, &cancel)).unwrap();
            handle.invoke_mut(move |tools| {
                if !cancel.load(Ordering::Relaxed) {
                    tools.scanned(report);
                }
            });
        });
    }

    #[qslot]
    fn cancel(&mut self) {
        self.cancel_flag.store(true, Ordering::Relaxed);
    }

    #[qslot]
    fn reveal(&mut self, location: String) {
        let handle = self.get_thread_handle();
        std::thread::spawn(move || {
            if let Err(e) = reveal_file(&location) {
                handle.invoke_mut(move |tools| tools.failed(e.to_string()));
            }
        });
    }
}
