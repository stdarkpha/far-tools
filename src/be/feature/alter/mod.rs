#[cfg(test)]
mod tests;

use crate::be::{
    feature::neat::transfer,
    utils::files::{Listed, existing, local_path, scan_selection, unchanged},
};
use qtbridge::{QmlObject, qobject};
use serde::Deserialize;
use serde_json::json;
use std::{
    collections::HashSet,
    fs, io,
    path::{Component, Path, PathBuf},
    sync::{
        Arc,
        atomic::{AtomicBool, Ordering},
    },
};

type Moves = Vec<(PathBuf, PathBuf)>;

#[derive(Deserialize)]
struct Item {
    url: String,
    name: String,
    dirs: Vec<String>,
}

#[derive(Deserialize)]
struct Request {
    files: Vec<Item>,
    /// Folder URL, or empty to rename in place.
    target: String,
    copy: bool,
    #[serde(default)]
    expect: Vec<Listed>,
}

const STALE: &str = "Files are missing or changed";

fn component(name: &str) -> io::Result<&str> {
    let mut parts = Path::new(name).components();
    match (parts.next(), parts.next()) {
        (Some(Component::Normal(part)), None) if part == name && !name.contains('\0') => Ok(name),
        _ => Err(io::Error::other(format!("Invalid name: {name:?}"))),
    }
}

/// Check the whole batch before anything is written.
fn prepare(request: &Request) -> io::Result<Moves> {
    let mut pairs = Moves::new();
    for item in &request.files {
        let src = local_path(&item.url)?;
        if !src.symlink_metadata()?.is_file() {
            return Err(io::Error::other(format!(
                "Not a regular file: {}",
                src.display()
            )));
        }
        let mut dst = if request.target.is_empty() {
            src.parent().unwrap().to_owned()
        } else {
            local_path(&request.target)?
        };
        for dir in &item.dirs {
            dst.push(component(dir)?);
        }
        dst.push(component(&item.name)?);
        if src != dst || request.copy {
            pairs.push((src, dst));
        }
    }
    let sources: HashSet<_> = pairs.iter().map(|p| &p.0).collect();
    let mut targets = HashSet::new();
    for (_, dst) in &pairs {
        let vacated = !request.copy && sources.contains(dst);
        if !targets.insert(dst) || (!vacated && dst.symlink_metadata().is_ok()) {
            return Err(io::Error::new(
                io::ErrorKind::AlreadyExists,
                format!("Already exists: {}", dst.display()),
            ));
        }
    }
    Ok(pairs)
}

/// Park files whose current name another file needs, so swaps and chains work.
fn stage(pairs: Moves) -> Moves {
    let targets: HashSet<_> = pairs.iter().map(|p| p.1.clone()).collect();
    let (mut moves, mut last) = (Moves::new(), Moves::new());
    for (i, (src, dst)) in pairs.into_iter().enumerate() {
        if targets.contains(&src) {
            let parked = src.with_file_name(format!(".fartools-alter-{}-{i}", std::process::id()));
            moves.push((src, parked.clone()));
            last.push((parked, dst));
        } else {
            last.push((src, dst));
        }
    }
    moves.append(&mut last);
    moves
}

fn move_file(src: &Path, dst: &Path) -> io::Result<()> {
    let mut path = tempfile::TempPath::try_from_path(src)?;
    // Without this a failed rename would delete the user's file on drop.
    path.disable_cleanup(true);
    match path.persist_noclobber(dst) {
        Ok(()) => Ok(()),
        Err(e)
            if matches!(
                e.error.kind(),
                io::ErrorKind::AlreadyExists | io::ErrorKind::NotFound
            ) =>
        {
            Err(e.error)
        }
        // Another device, or a filesystem without no-replace renames.
        Err(_) => transfer(src, dst, true),
    }
}

/// All or nothing: a failure walks the finished moves back.
fn replay(moves: &Moves) -> io::Result<()> {
    for (i, (src, dst)) in moves.iter().enumerate() {
        let result = fs::create_dir_all(dst.parent().unwrap()).and_then(|()| move_file(src, dst));
        if let Err(e) = result {
            let mut message = format!("{}: {e}", src.display());
            for (from, to) in moves[..i].iter().rev() {
                if let Err(e) = move_file(to, from) {
                    message += &format!("\nLeft at {}: {e}", to.display());
                }
            }
            return Err(io::Error::other(message));
        }
    }
    Ok(())
}

fn reversed(moves: &Moves) -> Moves {
    moves
        .iter()
        .rev()
        .map(|(a, b)| (b.clone(), a.clone()))
        .collect()
}

/// Returns the number of files written and the moves to keep for Revert.
fn apply(request: &Request) -> io::Result<(usize, Moves)> {
    if !unchanged(&request.expect) {
        return Err(io::Error::other(STALE));
    }
    let pairs = prepare(request)?;
    let count = pairs.len();
    if request.copy {
        for (i, (src, dst)) in pairs.iter().enumerate() {
            fs::create_dir_all(dst.parent().unwrap())
                .and_then(|()| transfer(src, dst, false))
                .map_err(|e| {
                    io::Error::other(format!("Copied {i} of {count}. {}: {e}", src.display()))
                })?;
        }
        return Ok((count, Moves::new()));
    }
    let moves = stage(pairs);
    replay(&moves)?;
    Ok((count, moves))
}

#[derive(Default)]
pub struct AlterTools {
    scan_flag: Arc<AtomicBool>,
    busy: bool,
    journal: Moves,
}

#[qobject(Singleton, ConvertToCamelCase)]
impl AlterTools {
    #[qsignal]
    fn scanned(&mut self, folder: String, deep: bool, report: String);
    #[qsignal]
    fn finished(&mut self, report: String);

    /// `only` is a JSON list of URLs to limit the listing to; empty lists the folder.
    #[qslot]
    fn scan(&mut self, folder: String, deep: bool, only: String) {
        self.scan_flag.store(true, Ordering::Relaxed);
        self.scan_flag = Arc::default();
        let flag = self.scan_flag.clone();
        let handle = self.get_thread_handle();
        std::thread::spawn(move || {
            let only: Vec<String> = serde_json::from_str(&only).unwrap_or_default();
            let roots = if only.is_empty() {
                vec![folder.clone()]
            } else {
                existing(only)
            };
            let mut result = scan_selection(&roots, deep, &flag);
            // File URLs are canonical, so report the root the same way.
            if let Some(root) = result.folders.first_mut()
                && let Ok(path) = local_path(&folder).and_then(fs::canonicalize)
                && let Ok(url) = url::Url::from_file_path(path)
            {
                *root = url.into();
            }
            if !result.cancelled {
                let report = serde_json::to_string(&result).unwrap();
                handle.invoke_mut(move |tools| {
                    if !flag.load(Ordering::Relaxed) {
                        tools.scanned(folder, deep, report);
                    }
                });
            }
        });
    }

    #[qslot]
    fn can_revert(&self) -> bool {
        !self.journal.is_empty()
    }

    #[qslot]
    fn apply(&mut self, request: String) {
        self.run(move |journal| {
            let request = serde_json::from_str(&request).map_err(io::Error::other)?;
            let (count, moves) = apply(&request)?;
            if !moves.is_empty() {
                *journal = moves;
            }
            Ok(count)
        });
    }

    /// Undo the last rename or move of this session.
    #[qslot]
    fn revert(&mut self) {
        self.run(|journal| {
            replay(&reversed(journal))?;
            Ok(std::mem::take(journal).len())
        });
    }
}

impl AlterTools {
    fn run(&mut self, job: impl FnOnce(&mut Moves) -> io::Result<usize> + Send + 'static) {
        if self.busy {
            return;
        }
        self.busy = true;
        let mut journal = self.journal.clone();
        let handle = self.get_thread_handle();
        std::thread::spawn(move || {
            let report = match job(&mut journal) {
                Ok(done) => json!({ "done": done }),
                Err(e) => json!({ "error": e.to_string(), "stale": e.to_string() == STALE }),
            }
            .to_string();
            handle.invoke_mut(move |tools| {
                tools.busy = false;
                tools.journal = journal;
                tools.finished(report);
            });
        });
    }
}
