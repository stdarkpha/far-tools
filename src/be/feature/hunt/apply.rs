use super::{
    QUARANTINE, check,
    scan::{Entry, Report, scan, stale},
};
use crate::be::utils::files::{Listed, unchanged};
use serde::{Deserialize, Serialize};
use std::{
    collections::HashSet,
    fs::{self, File},
    io,
    path::{Path, PathBuf},
    sync::atomic::AtomicBool,
};

#[derive(Deserialize)]
#[serde(rename_all = "lowercase")]
enum Action {
    Delete,
    Quarantine,
}

#[derive(Deserialize)]
struct Request {
    action: Action,
    urls: Vec<String>,
    #[serde(default)]
    expect: Vec<Listed>,
    /// Scan options of a saved review, to rebuild a snapshot no longer held.
    scan: Option<serde_json::Value>,
}

#[derive(Default, Serialize)]
pub(super) struct Change {
    #[serde(skip_serializing_if = "std::ops::Not::not")]
    pub stale: bool,
    /// Past validation: a failure from here on may follow finished changes.
    #[serde(skip)]
    pub writing: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub quarantine: Option<PathBuf>,
}

fn recovery_dir(entries: &[(&Entry, &Entry)], data: Option<PathBuf>) -> io::Result<PathBuf> {
    let root = data
        .ok_or_else(|| io::Error::other("No local data directory"))?
        .join(QUARANTINE);
    fs::create_dir_all(&root)?;
    if root.symlink_metadata()?.is_symlink() {
        return Err(io::Error::other("Unsafe quarantine directory"));
    }
    let mut builder = tempfile::Builder::new();
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        builder.permissions(fs::Permissions::from_mode(0o700));
    }
    let dir = builder.prefix("batch-").tempdir_in(root)?;
    let urls: Vec<_> = entries.iter().map(|(entry, _)| &entry.file.url).collect();
    fs::write(
        dir.path().join("originals.json"),
        serde_json::to_vec_pretty(&urls)?,
    )?;
    Ok(dir.keep())
}

// Copy across volumes into a private batch. Never unlink the source on a failed copy.
fn preserve(entry: &Entry, dir: &Path, index: usize, flag: &AtomicBool) -> io::Result<()> {
    let folder = dir.join(index.to_string());
    fs::create_dir(&folder)?;
    let path = folder.join(entry.path.file_name().unwrap());

    let mut target = File::create_new(&path)?;
    let result = (|| {
        entry.verify(flag, &mut target)?;
        target.sync_all()
    })();
    if result.is_err() {
        drop(target);
        let _ = fs::remove_file(path);
    }
    result
}

pub(super) fn apply(
    snapshot: Option<&Report>,
    input: &str,
    flag: &AtomicBool,
    progress: impl Fn(usize, usize),
    change: &mut Change,
    data: Option<PathBuf>,
) -> io::Result<()> {
    let request: Request = serde_json::from_str(input)?;
    if !unchanged(&request.expect) {
        change.stale = true;
        return Ok(());
    }
    let rebuilt;
    let report = match (snapshot, &request.scan) {
        (Some(report), _) => report,
        (None, Some(options)) => {
            rebuilt = scan(&options.to_string(), flag, |done, total, _| {
                progress(done, total)
            })?;
            &rebuilt
        }
        (None, None) => return Err(io::Error::other("Scan before applying changes")),
    };
    // A rebuilt review must still show what the user saw, or the kept copy could be a stranger.
    let seen: Option<HashSet<_>> = snapshot
        .is_none()
        .then(|| request.expect.iter().flat_map(|e| &e.urls).collect());
    let mismatch = |message| {
        if seen.is_some() {
            stale()
        } else {
            io::Error::other(message)
        }
    };
    let urls: HashSet<_> = request.urls.iter().collect();
    if urls.is_empty() || urls.len() != request.urls.len() {
        return Err(io::Error::other("Invalid selection"));
    }
    let mut plan = Vec::new();
    for group in &report.groups {
        check(flag)?;
        let (selected, retained): (Vec<_>, Vec<_>) =
            group.files.iter().partition(|e| urls.contains(&e.file.url));
        if selected.is_empty() {
            continue;
        }
        if let Some(seen) = &seen
            && group.files.iter().any(|e| !seen.contains(&e.file.url))
        {
            return Err(stale());
        }
        let keeper = retained
            .first()
            .ok_or_else(|| mismatch("Keep at least one file per group"))?;
        for entry in &group.files {
            entry.verify(flag, io::sink())?;
        }
        plan.extend(selected.into_iter().map(|entry| (entry, *keeper)));
    }
    if plan.len() != urls.len() {
        return Err(mismatch("Selection not in last scan"));
    }
    check(flag)?;
    change.writing = true;
    if matches!(request.action, Action::Quarantine) {
        change.quarantine = Some(recovery_dir(&plan, data)?);
    }
    let total = plan.len();
    progress(0, total);
    for (index, (entry, keeper)) in plan.into_iter().enumerate() {
        check(flag)?;
        entry.validate()?;
        if let Some(dir) = &change.quarantine {
            preserve(entry, dir, index, flag)?;
        }
        keeper.validate()?;
        entry.validate()?;
        check(flag)?;
        fs::remove_file(&entry.path)?;
        progress(index + 1, total);
    }
    Ok(())
}
