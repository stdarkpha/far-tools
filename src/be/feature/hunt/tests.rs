use super::{
    apply::{Change, apply},
    scan::{Report, scan},
    *,
};
use std::{fs, path::Path};
use tempfile::tempdir;
use url::Url;

fn url(path: &Path) -> String {
    Url::from_file_path(path).unwrap().into()
}

fn request(path: &Path, visual: bool, quick: bool, aspect: u32) -> String {
    json!({"folders":[url(path)], "visual":visual,"quick":quick,"threshold":0,"aspect":aspect})
        .to_string()
}

fn inspect(path: &Path) -> Report {
    scan(
        &request(path, false, false, 0),
        &AtomicBool::default(),
        |_, _, _| {},
    )
    .unwrap()
}

fn remove(report: &Report, urls: &[&str]) -> io::Result<()> {
    apply(
        Some(report),
        &json!({"action":"delete","urls":urls}).to_string(),
        &AtomicBool::default(),
        |_, _| {},
        &mut Change::default(),
        None,
    )
}

#[test]
fn recursive_exact_and_selection_validation() {
    let dir = tempdir().unwrap();
    let root = dir.path();
    fs::create_dir(root.join("nested")).unwrap();
    fs::create_dir(root.join(QUARANTINE)).unwrap();
    for name in ["a #", "nested/b"] {
        fs::write(root.join(name), b"copy").unwrap();
    }
    fs::write(root.join(QUARANTINE).join("hidden"), b"copy").unwrap();
    fs::write(root.join("c"), b"diff").unwrap();
    let report = inspect(root);
    assert_eq!(report.scanned, 3);
    assert_eq!(report.groups.len(), 1);
    let group = &report.groups[0];
    assert_eq!(group.files.len(), 2);
    assert_eq!(json!(group)["bytes"], 4);
    let a = &group.files[0].file.url;
    let b = &group.files[1].file.url;
    assert!(remove(&report, &[a, b]).is_err());
    assert!(remove(&report, &[a, a]).is_err());
    assert!(remove(&report, &[a, &url(&root.join("c"))]).is_err());
    remove(&report, &[b]).unwrap();
    assert!(root.join("a #").exists());
    assert!(!root.join("nested/b").exists());
}

#[test]
fn limited_scan_ignores_unselected_copies() {
    let dir = tempdir().unwrap();
    let root = dir.path();
    for name in ["a", "b", "c"] {
        fs::write(root.join(name), b"copy").unwrap();
    }
    let only = ["a", "b", "gone"].map(|name| url(&root.join(name)));
    let mut options: serde_json::Value =
        serde_json::from_str(&request(root, false, false, 0)).unwrap();
    options["only"] = json!(only);
    let report = scan(&options.to_string(), &AtomicBool::default(), |_, _, _| {}).unwrap();
    assert_eq!(report.groups[0].files.len(), 2);
    assert!(report.error.is_none());
    assert!(remove(&report, &[&url(&root.join("c"))]).is_err());
    assert_eq!(inspect(root).groups[0].files.len(), 3);
}

#[test]
fn stale_keeper_even_with_restored_timestamp() {
    let dir = tempdir().unwrap();
    let a = dir.path().join("a");
    let b = dir.path().join("b");
    fs::write(&a, b"same").unwrap();
    fs::copy(&a, &b).unwrap();
    let report = inspect(dir.path());
    let time = b.metadata().unwrap().modified().unwrap();
    fs::write(&b, b"edit").unwrap();
    fs::File::options()
        .write(true)
        .open(&b)
        .unwrap()
        .set_modified(time)
        .unwrap();
    assert!(remove(&report, &[&url(&a)]).is_err());
    assert!(a.exists());
}

#[cfg(unix)]
#[test]
fn rejects_redirected_parent() {
    let dir = tempdir().unwrap();
    let parent = dir.path().join("nested");
    let moved = dir.path().join("moved");
    fs::create_dir(&parent).unwrap();
    fs::write(parent.join("a"), b"same").unwrap();
    fs::write(dir.path().join("b"), b"same").unwrap();
    let report = inspect(dir.path());
    fs::rename(&parent, &moved).unwrap();
    std::os::unix::fs::symlink(&moved, &parent).unwrap();
    assert!(remove(&report, &[&url(&parent.join("a"))]).is_err());
    assert!(moved.join("a").exists());
}

#[test]
fn visual_aspect_and_quick_mode() {
    let dir = tempdir().unwrap();
    let root = dir.path();
    for (name, w, h) in [("a.png", 10, 10), ("b.png", 20, 20), ("c.png", 20, 10)] {
        image::GrayImage::from_fn(w, h, |x, _| image::Luma([(x * 200 / w) as u8]))
            .save(root.join(name))
            .unwrap();
    }
    fs::copy(root.join("a.png"), root.join("d.png")).unwrap();
    fs::write(root.join("bad.png"), b"broken").unwrap();
    fs::write(root.join("text"), b"not a photo").unwrap();
    let photos = |quick, aspect| {
        scan(
            &request(root, true, quick, aspect),
            &AtomicBool::default(),
            |_, _, _| {},
        )
        .unwrap()
    };
    let full = photos(false, 0);
    assert_eq!(full.skipped, 1);
    assert_eq!(full.groups[0].files.len(), 3);
    assert_eq!(json!(full)["groups"][0]["files"][1]["width"], 20);
    assert_eq!(photos(false, 50).groups[0].files.len(), 4);
    assert_eq!(photos(true, 50).groups[0].files.len(), 2);
}

#[test]
fn quarantine_keeps_same_names_and_maps_original_urls() {
    let dir = tempdir().unwrap();
    let root = dir.path();
    for name in ["a", "b", "c"] {
        fs::create_dir(root.join(name)).unwrap();
        fs::write(root.join(name).join("copy"), b"payload").unwrap();
    }
    let urls = [url(&root.join("a/copy")), url(&root.join("b/copy"))];
    let mut change = Change::default();
    apply(
        Some(&inspect(root)),
        &json!({"urls":urls,"action":"quarantine"}).to_string(),
        &AtomicBool::default(),
        |_, _| {},
        &mut change,
        Some(root.to_owned()),
    )
    .unwrap();
    let batch = change.quarantine.unwrap();
    assert_eq!(fs::read(batch.join("0/copy")).unwrap(), b"payload");
    assert_eq!(fs::read(batch.join("1/copy")).unwrap(), b"payload");
    let manifest = fs::read(batch.join("originals.json")).unwrap();
    assert_eq!(
        serde_json::from_slice::<Vec<String>>(&manifest).unwrap(),
        urls
    );
    assert!(root.join("c/copy").exists());
    assert_eq!(inspect(root).scanned, 1);
}

#[test]
fn cancellation_and_bounds() {
    let dir = tempdir().unwrap();
    assert!(
        scan(
            &request(dir.path(), false, false, 0),
            &AtomicBool::new(true),
            |_, _, _| panic!()
        )
        .is_err()
    );
    assert!(
        scan(
            &request(dir.path(), true, false, 51),
            &AtomicBool::default(),
            |_, _, _| panic!()
        )
        .is_err()
    );
}

#[test]
fn visual_progress_names_the_current_image_and_counts_skips() {
    let dir = tempdir().unwrap();
    let root = dir.path();
    image::GrayImage::new(16, 16)
        .save(root.join("a.png"))
        .unwrap();
    fs::write(root.join("b.jpg"), b"invalid").unwrap();
    let mut updates = Vec::new();
    let report = scan(
        &request(root, true, false, 0),
        &AtomicBool::default(),
        |done, total, name| updates.push((done, total, name.to_owned())),
    )
    .unwrap();
    assert_eq!(report.scanned, 1);
    assert_eq!(report.skipped, 1);
    assert_eq!(
        updates,
        [
            (0, 2, "a.png".into()),
            (1, 2, "b.jpg".into()),
            (2, 2, String::new())
        ]
    );
}

#[test]
fn saved_review_applies_only_while_disk_matches() {
    let dir = tempdir().unwrap();
    let root = dir.path();
    for name in ["a", "b"] {
        fs::write(root.join(name), b"same").unwrap();
    }
    let saved = inspect(root);
    let expect: Vec<_> = saved.groups[0]
        .files
        .iter()
        .map(|e| json!({"urls":[e.file.url],"size":e.file.size,"mtime":e.file.mtime}))
        .collect();
    let options: serde_json::Value = serde_json::from_str(&request(root, false, false, 0)).unwrap();
    let input =
        json!({"action":"delete","urls":[url(&root.join("a"))],"expect":expect,"scan":options})
            .to_string();
    let run = || {
        let mut change = Change::default();
        let result = apply(
            None,
            &input,
            &AtomicBool::default(),
            |_, _| {},
            &mut change,
            None,
        );
        (
            change.stale || result.as_ref().is_err_and(scan::is_stale),
            result,
        )
    };
    // A copy the user never saw joined the group.
    fs::write(root.join("c"), b"same").unwrap();
    assert!(run().0);
    fs::remove_file(root.join("c")).unwrap();
    // The copy being kept is gone.
    fs::rename(root.join("b"), root.join("moved")).unwrap();
    assert!(run().0);
    assert!(root.join("a").exists());
    fs::rename(root.join("moved"), root.join("b")).unwrap();
    let (stale, result) = run();
    result.unwrap();
    assert!(!stale && !root.join("a").exists() && root.join("b").exists());
}
