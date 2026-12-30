use super::{QUARANTINE, check};
use crate::be::utils::files::{self, ScannedFile};
use image::{ImageReader, imageops::FilterType};
use serde::{Deserialize, Serialize};
use std::{
    collections::HashMap,
    fs::{self, File},
    io::{self, Read},
    path::{Path, PathBuf},
    sync::atomic::AtomicBool,
    time::{SystemTime, UNIX_EPOCH},
};
use xxhash_rust::xxh3::Xxh3;

#[derive(Deserialize)]
struct Options {
    folders: Vec<String>,
    /// Limits the scan to these files and folders. Empty scans `folders`.
    #[serde(default)]
    only: Vec<String>,
    visual: bool,
    quick: bool,
    threshold: u32,
    aspect: u32,
}

#[derive(Default, Serialize)]
#[serde(rename_all = "camelCase")]
pub(super) struct Report {
    pub folders: Vec<String>,
    pub groups: Vec<Group>,
    pub scanned: usize,
    pub skipped: usize,
    pub elapsed_ms: u128,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error: Option<String>,
}

#[derive(Default, Serialize)]
pub(super) struct Group {
    pub files: Vec<Entry>,
    bytes: u64,
}

#[derive(Serialize)]
pub(super) struct Entry {
    #[serde(flatten)]
    pub file: ScannedFile,
    width: u32,
    height: u32,
    distance: u32,
    #[serde(skip)]
    pub path: PathBuf,
    #[serde(skip)]
    stamp: Stamp,
    #[serde(skip)]
    digest: u64,
    #[serde(skip)]
    perceptual: u64,
}

#[derive(PartialEq)]
struct Stamp {
    modified: SystemTime,
    #[cfg(unix)]
    identity: (u64, u64),
}

const STALE: &str = "File changed or redirected; scan again";

pub(super) fn stale() -> io::Error {
    io::Error::other(STALE)
}

/// The failure means the disk no longer matches what was scanned.
pub(super) fn is_stale(error: &io::Error) -> bool {
    error.kind() == io::ErrorKind::NotFound || error.to_string() == STALE
}

impl Stamp {
    fn read(path: &Path, file: &ScannedFile) -> io::Result<Self> {
        let meta = fs::symlink_metadata(path)?;
        let modified = meta.modified()?;
        if !meta.is_file()
            || meta.len() != file.size
            || files::canonical(path)? != path
            || modified
                .duration_since(UNIX_EPOCH)
                .unwrap_or_default()
                .as_millis()
                != file.mtime as u128
        {
            return Err(stale());
        }
        Ok(Self {
            modified,
            #[cfg(unix)]
            identity: {
                use std::os::unix::fs::MetadataExt;
                (meta.dev(), meta.ino())
            },
        })
    }
}

impl Entry {
    pub fn validate(&self) -> io::Result<()> {
        if Stamp::read(&self.path, &self.file)? != self.stamp {
            return Err(stale());
        }
        Ok(())
    }

    pub fn verify(&self, flag: &AtomicBool, output: impl io::Write) -> io::Result<()> {
        self.validate()?;
        if digest(&self.path, flag, output)? != self.digest {
            return Err(stale());
        }
        self.validate()
    }

    fn inspect(
        file: ScannedFile,
        path: PathBuf,
        opts: &Options,
        flag: &AtomicBool,
    ) -> io::Result<Self> {
        let stamp = Stamp::read(&path, &file)?;
        let (width, height, perceptual) = if opts.visual {
            photo(&path, opts.quick).map_err(io::Error::other)?
        } else {
            (0, 0, 0)
        };
        let entry = Self {
            digest: digest(&path, flag, io::sink())?,
            file,
            path,
            stamp,
            width,
            height,
            perceptual,
            distance: 0,
        };
        entry.validate()?;
        Ok(entry)
    }
}

fn digest(path: &Path, flag: &AtomicBool, mut output: impl io::Write) -> io::Result<u64> {
    let mut file = File::open(path)?;
    let mut hash = Xxh3::new();
    let mut buf = [0; 65536];
    loop {
        check(flag)?;
        let n = file.read(&mut buf)?;
        if n == 0 {
            return Ok(hash.digest());
        }
        hash.update(&buf[..n]);
        output.write_all(&buf[..n])?;
    }
}

fn equal(a: &Entry, b: &Entry, flag: &AtomicBool) -> io::Result<bool> {
    a.validate()?;
    b.validate()?;
    let mut left = File::open(&a.path)?;
    let mut right = File::open(&b.path)?;
    let (mut x, mut y) = ([0; 32768], [0; 32768]);
    loop {
        check(flag)?;
        let n = left.read(&mut x)?;
        if n == 0 {
            return Ok(right.read(&mut y)? == 0);
        }
        right.read_exact(&mut y[..n])?;
        if x[..n] != y[..n] {
            return Ok(false);
        }
    }
}

fn photo(path: &Path, quick: bool) -> image::ImageResult<(u32, u32, u64)> {
    let reader = ImageReader::open(path)?.with_guessed_format()?;
    if quick {
        let (w, h) = reader.into_dimensions()?;
        return Ok((w, h, 0));
    }
    let image = reader.decode()?;
    // Horizontal difference hash over a 9 x 8 luminance thumbnail.
    let thumb = image.resize_exact(9, 8, FilterType::Triangle).to_luma8();
    let mut hash = 0;
    for row in thumb.as_raw().as_chunks::<9>().0 {
        for pair in row.windows(2) {
            hash = (hash << 1) | u64::from(pair[0] > pair[1]);
        }
    }
    Ok((image.width(), image.height(), hash))
}

fn matches(
    anchor: &Entry,
    candidate: &mut Entry,
    opts: &Options,
    flag: &AtomicBool,
) -> io::Result<bool> {
    if !opts.visual || opts.quick {
        return equal(anchor, candidate, flag);
    }
    let a = anchor.width as u128 * candidate.height as u128;
    let b = candidate.width as u128 * anchor.height as u128;
    let distance = (anchor.perceptual ^ candidate.perceptual).count_ones();
    if distance <= opts.threshold && a.abs_diff(b) * 100 <= a.max(b) * opts.aspect as u128 {
        candidate.distance = distance;
        return Ok(true);
    }
    Ok(false)
}

pub(super) fn scan(
    input: &str,
    flag: &AtomicBool,
    mut progress: impl FnMut(usize, usize, &str),
) -> io::Result<Report> {
    let opts: Options = serde_json::from_str(input)?;
    if opts.folders.is_empty() || opts.threshold > 30 || opts.aspect > 50 {
        return Err(io::Error::other(
            "Invalid folders, threshold or aspect tolerance",
        ));
    }
    let roots = if opts.only.is_empty() {
        opts.folders.clone()
    } else {
        files::existing(opts.only.clone())
    };
    for root in &roots {
        check(flag)?;
        let path = files::local_path(root)?;
        if path.ancestors().any(Path::is_symlink) {
            return Err(io::Error::other("Scan folders cannot be symlinks"));
        }
    }
    let scan = files::scan_selection(&roots, true, flag);
    check(flag)?;
    let mut report = Report {
        folders: scan.folders,
        skipped: scan.skipped,
        error: scan.error,
        ..Report::default()
    };
    let exact = !opts.visual || opts.quick;
    let mut sizes = HashMap::new();
    let mut candidates = Vec::new();
    for file in scan.files {
        check(flag)?;
        let path = files::local_path(&file.url)?;
        if path.iter().any(|part| part == QUARANTINE) {
            continue;
        }
        if opts.visual
            && !matches!(
                file.ext.as_str(),
                "jpg" | "jpeg" | "jfif" | "png" | "webp" | "gif" | "bmp"
            )
        {
            continue;
        }
        *sizes.entry(file.size).or_insert(0usize) += 1;
        candidates.push((file, path));
    }
    candidates.sort_unstable_by(|a, b| a.0.url.cmp(&b.0.url));
    let total = candidates.len();
    // Keep collision groups separate. Visual matches always compare to the first file,
    // never a chain of progressively less similar neighbours.
    let mut buckets: HashMap<(u64, u64), Vec<Group>> = HashMap::new();
    for (i, (file, path)) in candidates.into_iter().enumerate() {
        check(flag)?;
        progress(i, total, &file.name);
        let result = (|| -> io::Result<()> {
            if exact && sizes[&file.size] == 1 {
                return Ok(());
            }
            let mut entry = Entry::inspect(file, path, &opts, flag)?;
            let key = if exact {
                (entry.file.size, entry.digest)
            } else {
                (0, 0)
            };
            let groups = buckets.entry(key).or_default();
            for group in groups.iter_mut() {
                check(flag)?;
                if matches(&group.files[0], &mut entry, &opts, flag)? {
                    group.bytes += entry.file.size;
                    group.files.push(entry);
                    return Ok(());
                }
            }
            groups.push(Group {
                files: vec![entry],
                bytes: 0,
            });
            Ok(())
        })();
        if result.is_err() {
            check(flag)?;
            report.skipped += 1;
        } else {
            report.scanned += 1;
        }
    }
    progress(total, total, "");
    report.groups = buckets
        .into_values()
        .flatten()
        .filter(|g| g.files.len() > 1)
        .collect();
    report
        .groups
        .sort_unstable_by(|a, b| a.files[0].file.url.cmp(&b.files[0].file.url));
    Ok(report)
}
