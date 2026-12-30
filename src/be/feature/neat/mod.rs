use crate::be::utils::files::{Listed, canonical, local_path, scan_selection, unchanged};
use qtbridge::{QmlObject, qobject};
use serde::Deserialize;
use serde_json::json;
use std::{
    fs::{self, File},
    io,
    path::{Path, PathBuf},
};

#[derive(Deserialize)]
#[serde(rename_all = "lowercase")]
enum Layout {
    Category,
    Extension,
    Selection,
}

#[derive(Deserialize)]
struct Selected {
    url: String,
    category: String,
}

#[derive(Deserialize)]
struct Request {
    target: String,
    layout: Layout,
    moving: bool,
    files: Vec<Selected>,
    #[serde(default)]
    expect: Vec<Listed>,
}

fn destination(root: &Path, layout: &Layout, source: &Path, category: &str) -> io::Result<PathBuf> {
    let group = match layout {
        Layout::Category => Some(category.to_owned()),
        Layout::Extension => Some(source.extension().filter(|s| !s.is_empty()).map_or_else(
            || "no_ext".to_owned(),
            |s| format!(".{}", s.to_string_lossy().to_lowercase()),
        )),
        Layout::Selection => None,
    };
    let mut dir = root.to_owned();
    if let Some(name) = group {
        if name.trim().is_empty()
            || name.contains(['/', '\\', ':'])
            || name.trim_end().ends_with('.')
        {
            return Err(io::Error::other("Invalid output folder name"));
        }
        dir.push(name);
        if let Err(e) = fs::create_dir(&dir)
            && (e.kind() != io::ErrorKind::AlreadyExists || !dir.symlink_metadata()?.is_dir())
        {
            return Err(e);
        }
    }
    Ok(dir.join(
        source
            .file_name()
            .ok_or_else(|| io::Error::other("Missing filename"))?,
    ))
}

pub(super) fn transfer(src: &Path, dst: &Path, moving: bool) -> io::Result<()> {
    if !src.symlink_metadata()?.is_file() {
        return Err(io::Error::other("Not a regular file"));
    }
    // Unlike rename, hard_link never replaces a destination on Unix.
    if moving {
        match fs::hard_link(src, dst) {
            Ok(()) => return fs::remove_file(src),
            Err(e) if e.kind() == io::ErrorKind::AlreadyExists => return Err(e),
            Err(_) => (), // Cross-device move or filesystem without hard links.
        }
    }
    let mut input = File::open(src)?;
    let before = input.metadata()?;
    let mut options = File::options();
    options.write(true).create_new(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::{OpenOptionsExt, PermissionsExt};
        options.mode(before.permissions().mode() & 0o777);
    }
    let mut output = options.open(dst)?;
    let mut copy = || -> io::Result<()> {
        if io::copy(&mut input, &mut output)? != before.len()
            || input.metadata()?.modified()? != before.modified()?
        {
            return Err(io::Error::other("File changed while copying"));
        }
        output.set_modified(before.modified()?)?;
        output.sync_all()
    };
    if let Err(e) = copy() {
        drop(output);
        let _ = fs::remove_file(dst);
        return Err(e);
    }
    if moving {
        let current = src.symlink_metadata()?;
        if !current.is_file()
            || current.len() != before.len()
            || current.modified()? != before.modified()?
        {
            return Err(io::Error::other("Source changed; kept both files"));
        }
        #[cfg(unix)]
        {
            use std::os::unix::fs::MetadataExt;
            if (current.dev(), current.ino()) != (before.dev(), before.ino()) {
                return Err(io::Error::other("Source replaced; kept both files"));
            }
        }
        fs::remove_file(src)?;
    }
    Ok(())
}

fn organize(request: Request) -> io::Result<String> {
    if !unchanged(&request.expect) {
        return Ok(json!({"stale": true}).to_string());
    }
    let target = canonical(local_path(&request.target)?)?;
    if !target.is_dir() {
        return Err(io::Error::other("Choose a destination folder"));
    }
    let mut completed = Vec::new();
    let mut first_error = None;
    for file in &request.files {
        let result = local_path(&file.url).and_then(|src| {
            let dst = destination(&target, &request.layout, &src, &file.category)?;
            transfer(&src, &dst, request.moving)
        });
        match result {
            Ok(()) => completed.push(&file.url),
            Err(e) => {
                first_error.get_or_insert_with(|| format!("{}: {e}", file.url));
            }
        }
    }
    Ok(json!({
        "done": completed.len(),
        "completed": completed,
        "total": request.files.len(),
        "moving": request.moving,
        "error": first_error
    })
    .to_string())
}

#[derive(Deserialize)]
struct QuickGroup {
    expect: Vec<Listed>,
    layout: Layout,
    categories: std::collections::HashMap<String, String>,
    fallback: String,
    moving: bool,
}

fn group_selection(request: QuickGroup) -> io::Result<serde_json::Value> {
    if matches!(request.layout, Layout::Selection)
        || request.expect.is_empty()
        || !unchanged(&request.expect)
    {
        return Ok(json!({"stale": true}));
    }
    let roots: Vec<_> = request
        .expect
        .iter()
        .flat_map(|item| item.urls.iter().cloned())
        .collect();
    // Only immediate children: never descend into a previous run's output folders.
    let scan = scan_selection(&roots, false, &Default::default());
    if let Some(error) = scan.error {
        return Err(io::Error::other(error));
    }
    if !unchanged(&request.expect) {
        return Ok(json!({"stale":true}));
    }
    let total = scan.files.len();
    let mut done = 0;
    let mut skipped = 0;
    let mut error = None;
    for file in scan.files {
        let category = request
            .categories
            .get(&file.ext)
            .unwrap_or(&request.fallback);
        let result = local_path(&file.url).and_then(|src| {
            let root = src
                .parent()
                .ok_or_else(|| io::Error::other("Missing parent folder"))?;
            let listed = Listed {
                urls: vec![file.url],
                size: Some(file.size),
                mtime: file.mtime,
            };
            if !unchanged(&[listed]) {
                return Err(io::Error::other("Source changed or missing"));
            }
            let dst = destination(root, &request.layout, &src, category)?;
            transfer(&src, &dst, request.moving)
        });
        match result {
            Ok(()) => done += 1,
            Err(e) if e.kind() == io::ErrorKind::AlreadyExists => skipped += 1,
            Err(e) => {
                error.get_or_insert_with(|| format!("{}: {e}", file.name));
            }
        }
    }
    Ok(json!({"done":done,"total":total,"skipped":skipped,"moving":request.moving,"error":error}))
}

#[derive(Default)]
pub struct Organizer {}

#[qobject(Singleton)]
impl Organizer {
    #[qsignal]
    fn finished(&mut self, report: String);

    #[qsignal]
    fn grouped(&mut self, report: String);

    #[qslot]
    fn group(&mut self, payload: String) {
        let handle = self.get_thread_handle();
        std::thread::spawn(move || {
            let result = serde_json::from_str(&payload)
                .map_err(io::Error::other)
                .and_then(group_selection)
                .unwrap_or_else(|e| json!({"error":e.to_string()}));
            handle.invoke_mut(move |organizer| organizer.grouped(result.to_string()));
        });
    }

    #[qslot]
    fn process(&mut self, payload: String) {
        let handle = self.get_thread_handle();
        std::thread::spawn(move || {
            let result = serde_json::from_str(&payload)
                .map_err(io::Error::other)
                .and_then(organize)
                .unwrap_or_else(|e| json!({"error":e.to_string()}).to_string());
            handle.invoke_mut(move |organizer| organizer.finished(result));
        });
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::be::utils::files::scan_folders;
    use url::Url;

    struct Sandbox(PathBuf);
    impl Sandbox {
        fn new() -> Self {
            let root = std::env::temp_dir().join(format!(
                "fartools-{}-{}",
                std::process::id(),
                std::time::SystemTime::now()
                    .duration_since(std::time::UNIX_EPOCH)
                    .unwrap()
                    .as_nanos()
            ));
            fs::create_dir(&root).unwrap();
            Self(root)
        }
    }
    impl Drop for Sandbox {
        fn drop(&mut self) {
            let _ = fs::remove_dir_all(&self.0);
        }
    }
    fn url(path: &Path) -> String {
        Url::from_file_path(path).unwrap().into()
    }

    #[test]
    fn quick_groups_only_selected_files_and_skips_collisions() {
        let dir = Sandbox::new();
        let other = dir.0.join("other");
        fs::create_dir(&other).unwrap();
        let a = dir.0.join("one.TXT");
        let b = other.join("two.png");
        fs::write(&a, b"one").unwrap();
        fs::write(&b, b"two").unwrap();
        fs::write(dir.0.join("sibling.txt"), b"untouched").unwrap();
        let listed = |p: &Path| {
            let meta = fs::metadata(p).unwrap();
            Listed {
                urls: vec![url(p)],
                size: meta.is_file().then(|| meta.len()),
                mtime: crate::be::utils::files::unix_ms(meta.modified()),
            }
        };
        let request = |layout, expect| QuickGroup {
            layout,
            expect,
            categories: [("txt".into(), "Document".into())].into(),
            fallback: "Others".into(),
            moving: false,
        };
        let selected = || request(Layout::Category, vec![listed(&a), listed(&b)]);
        assert_eq!(group_selection(selected()).unwrap()["done"], 2);
        assert_eq!(fs::read(other.join("Others/two.png")).unwrap(), b"two");
        assert!(!dir.0.join("Document/sibling.txt").exists());
        let output = dir.0.join("Document/one.TXT");
        fs::write(&output, b"keep").unwrap();
        assert_eq!(group_selection(selected()).unwrap()["skipped"], 2);
        assert_eq!(fs::read(output).unwrap(), b"keep");
        assert_eq!(
            group_selection(request(Layout::Extension, vec![listed(&dir.0)])).unwrap()["done"],
            2
        );
        assert_eq!(fs::read(dir.0.join(".txt/one.TXT")).unwrap(), b"one");
        assert!(!other.join(".png").exists());
        // Moving never replaces a file: a collision keeps the original in place.
        let mut moving = selected();
        moving.moving = true;
        assert_eq!(group_selection(moving).unwrap()["skipped"], 2);
        assert_eq!(fs::read(&a).unwrap(), b"one");
        fs::remove_file(other.join("Others/two.png")).unwrap();
        let mut moving = request(Layout::Category, vec![listed(&b)]);
        moving.moving = true;
        assert_eq!(group_selection(moving).unwrap()["done"], 1);
        assert!(!b.exists());
        assert_eq!(fs::read(other.join("Others/two.png")).unwrap(), b"two");
        fs::write(&b, b"two").unwrap();
        let stale = selected();
        fs::remove_file(&b).unwrap();
        assert_eq!(group_selection(stale).unwrap()["stale"], true);
    }

    #[test]
    fn surface_and_deep_scans_keep_distinct_urls() {
        let dir = Sandbox::new();
        let nested = dir.0.join("nested");
        fs::create_dir(&nested).unwrap();
        for root in [&dir.0, &nested] {
            fs::write(root.join("same #1.PDF"), b"123").unwrap();
        }
        fs::write(dir.0.join(".databank.db-wal"), b"ignored").unwrap();
        #[cfg(unix)]
        std::os::unix::fs::symlink(&dir.0, nested.join("cycle")).unwrap();
        let surface = scan_folders(&[url(&dir.0)], false);
        assert_eq!(surface.files.len(), 1);
        assert_eq!(surface.files[0].ext, "pdf");
        assert_eq!(surface.files[0].size, 3);
        let deep = scan_folders(
            &[url(&dir.0), url(&nested), url(&dir.0.join("missing"))],
            true,
        );
        assert_eq!(deep.files.len(), 2);
        assert_eq!(deep.folders.len(), 2);
        assert_ne!(deep.files[0].url, deep.files[1].url);
        assert_eq!(deep.skipped, 1);
    }

    #[test]
    fn layouts_copy_move_and_collisions() {
        let dir = Sandbox::new();
        let src = dir.0.join("photo.JPG");
        let out = dir.0.join("out");
        fs::create_dir(&out).unwrap();
        fs::write(&src, b"original").unwrap();
        let run = |layout, moving| {
            let report = organize(Request {
                target: url(&out),
                layout,
                moving,
                expect: vec![],
                files: vec![Selected {
                    url: url(&src),
                    category: "Picture".into(),
                }],
            })
            .unwrap();
            serde_json::from_str::<serde_json::Value>(&report).unwrap()["done"]
                .as_u64()
                .unwrap()
        };
        assert_eq!(run(Layout::Category, false), 1);
        assert_eq!(
            fs::read(out.join("Picture/photo.JPG")).unwrap(),
            b"original"
        );
        fs::write(&src, b"different").unwrap();
        assert_eq!(run(Layout::Category, true), 0);
        assert_eq!(
            fs::read(out.join("Picture/photo.JPG")).unwrap(),
            b"original"
        );
        assert_eq!(run(Layout::Extension, false), 1);
        assert!(out.join(".jpg/photo.JPG").is_file());
        assert_eq!(run(Layout::Selection, true), 1);
        assert_eq!(fs::read(out.join("photo.JPG")).unwrap(), b"different");
        assert!(!src.exists());
    }

    #[test]
    fn rejects_unsafe_groups_and_handles_missing_extensions() {
        let dir = Sandbox::new();
        let file = Path::new("README");
        assert_eq!(
            destination(&dir.0, &Layout::Extension, file, "").unwrap(),
            dir.0.join("no_ext/README")
        );
        for group in ["..", "../escape", "/absolute", "foo/bar", "C:\\test"] {
            assert!(destination(&dir.0, &Layout::Category, file, group).is_err());
        }
        #[cfg(unix)]
        {
            std::os::unix::fs::symlink(&dir.0, dir.0.join("link")).unwrap();
            assert!(destination(&dir.0, &Layout::Category, file, "link").is_err());
        }
    }
}
