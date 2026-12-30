use super::{apply::apply, *};
use std::{
    fs::{self, File},
    path::PathBuf,
    time::{Duration, UNIX_EPOCH},
};
use url::Url;

struct Folders(PathBuf);
impl Folders {
    fn new(name: &str) -> Self {
        let dir = std::env::temp_dir().join(format!("fartools-{name}-{}", std::process::id()));
        fs::create_dir(&dir).unwrap();
        let folders = Self(crate::be::utils::files::canonical(dir).unwrap());
        for i in 0..3 {
            fs::create_dir(folders.file(&i.to_string())).unwrap();
        }
        folders
    }
    fn file(&self, path: &str) -> PathBuf {
        self.0.join(path)
    }
    fn review(&self) -> Summary {
        let urls: Vec<_> = (0..3)
            .map(|i| {
                Url::from_directory_path(self.file(&i.to_string()))
                    .unwrap()
                    .to_string()
            })
            .collect();
        compare(&urls, &AtomicBool::new(false), Mode::Review, |_| {}).unwrap()
    }
}
impl Drop for Folders {
    fn drop(&mut self) {
        fs::remove_dir_all(&self.0).unwrap();
    }
}

fn request(action: &str, paths: &[&str], source: i32, target: i32, missing: bool) -> String {
    json!({"action":action,"paths":paths,"source":source,"target":target,"missingOnly":missing})
        .to_string()
}

#[test]
fn full_review_and_targeted_changes() {
    let dirs = Folders::new("review");
    for i in 0..101 {
        fs::write(dirs.file(&format!("0/z{i}")), "").unwrap();
    }
    for i in 0..2 {
        fs::create_dir_all(dirs.file(&format!("{i}/a/b"))).unwrap();
        let file = dirs.file(&format!("{i}/a/b/c"));
        fs::write(&file, if i == 0 { "old" } else { "new" }).unwrap();
        File::open(file)
            .unwrap()
            .set_modified(UNIX_EPOCH + Duration::from_secs(1000000 + i))
            .unwrap();
    }
    let snapshot = dirs.review();
    let report = serde_json::to_value(&snapshot).unwrap();
    assert_eq!(report["examples"].as_array().unwrap().len(), 100);
    assert_eq!(report["entries"].as_array().unwrap().len(), 102);
    let row = &report["entries"][0];
    let path = "a/b/c";
    assert_eq!(row["path"], path);
    assert_eq!(row["missing"], true);
    assert_eq!(row["newest"], 1);
    assert_eq!(
        row["records"][1],
        json!({"url":Url::from_file_path(dirs.file("1/a/b/c")).unwrap().to_string(),"size":3,"mtime":1000001000})
    );
    assert!(row["records"][2].is_null());
    let cancel = AtomicBool::new(false);
    let mut updates = vec![];
    apply(
        Some(&snapshot),
        &request("sync", &[path], -1, -1, true),
        &cancel,
        |v| updates.push(v),
    )
    .unwrap();
    assert_eq!(
        updates.last().unwrap(),
        &json!({"done":1,"total":1,"bytes":3,"totalBytes":3,"path":path})
    );
    assert_eq!(fs::read(dirs.file("0/a/b/c")).unwrap(), b"old");
    assert_eq!(fs::read(dirs.file("2/a/b/c")).unwrap(), b"new");
    let snapshot = dirs.review();
    assert_eq!(serde_json::to_value(&snapshot).unwrap()["conflicts"], 1);
    apply(
        Some(&snapshot),
        &request("sync", &[path], 0, 1, false),
        &cancel,
        |_| {},
    )
    .unwrap();
    assert_eq!(fs::read(dirs.file("1/a/b/c")).unwrap(), b"old");
    assert_eq!(
        fs::metadata(dirs.file("1/a/b/c"))
            .unwrap()
            .modified()
            .unwrap(),
        UNIX_EPOCH + Duration::from_secs(1000000)
    );
    apply(
        Some(&dirs.review()),
        &request("remove", &[path], -1, 2, false),
        &cancel,
        |_| {},
    )
    .unwrap();
    assert!(!dirs.file("2/a/b/c").exists());
    assert!(dirs.file("0/a/b/c").exists());
}

#[test]
fn rejects_invalid_or_stale_batches_before_writing() {
    let dirs = Folders::new("stale");
    fs::write(dirs.file("0/a"), "a").unwrap();
    fs::write(dirs.file("0/b"), "b").unwrap();
    let snapshot = dirs.review();
    let cancel = AtomicBool::new(false);
    let sync = request("sync", &["a", "b"], -1, -1, false);
    assert!(apply(None, &sync, &cancel, |_| {}).is_err());
    let run = |input: &str| apply(Some(&snapshot), input, &cancel, |_| {});
    for path in ["../a", "/a", "./a", "x", "a"] {
        assert!(run(&request("remove", &["a", path], -1, -1, false)).is_err());
    }
    assert!(run(&request("sync", &["a"], 2, 1, false)).is_err());
    assert!(run(&request("remove", &["a"], -1, 3, false)).is_err());
    fs::write(dirs.file("1/b"), "unexpected").unwrap();
    assert!(run(&sync).is_err());
    assert!(!dirs.file("1/a").exists());
    fs::remove_file(dirs.file("1/b")).unwrap();
    fs::write(dirs.file("0/b"), "changed").unwrap();
    assert!(run(&sync).is_err());
    assert!(run(&request("remove", &["b"], -1, -1, false)).is_err());
    assert!(dirs.file("0/b").exists());
    assert!(!dirs.file("1/a").exists());
}

#[test]
fn cancellation_preserves_existing_destination() {
    let dirs = Folders::new("cancel");
    fs::write(dirs.file("0/a"), vec![1; 131072]).unwrap();
    fs::write(dirs.file("1/a"), "old").unwrap();
    let cancel = AtomicBool::new(false);
    assert!(
        apply(
            Some(&dirs.review()),
            &request("sync", &["a"], 0, 1, false),
            &cancel,
            |_| cancel.store(true, Ordering::Relaxed)
        )
        .is_err()
    );
    assert_eq!(fs::read(dirs.file("1/a")).unwrap(), b"old");
    assert_eq!(fs::read_dir(dirs.file("1")).unwrap().count(), 1);
}

#[cfg(unix)]
#[test]
fn rejects_symlink_ancestors_and_leaves() {
    use std::os::unix::fs::symlink;
    let dirs = Folders::new("links");
    fs::create_dir(dirs.file("0/sub")).unwrap();
    fs::write(dirs.file("0/sub/a"), "data").unwrap();
    fs::create_dir(dirs.file("outside")).unwrap();
    let snapshot = dirs.review();
    let run = || {
        apply(
            Some(&snapshot),
            &request("sync", &["sub/a"], -1, 1, false),
            &AtomicBool::new(false),
            |_| {},
        )
    };
    symlink(dirs.file("outside"), dirs.file("1/sub")).unwrap();
    assert!(run().is_err());
    fs::remove_file(dirs.file("1/sub")).unwrap();
    fs::create_dir(dirs.file("1/sub")).unwrap();
    symlink(dirs.file("outside/a"), dirs.file("1/sub/a")).unwrap();
    assert!(run().is_err());
    assert!(!dirs.file("outside/a").exists());
}

#[test]
fn saved_review_applies_only_while_disk_matches() {
    let dirs = Folders::new("saved");
    fs::write(dirs.file("0/a"), "a").unwrap();
    let saved = serde_json::to_value(dirs.review()).unwrap();
    let input = json!({"action":"sync","paths":["a"],"source":-1,"target":-1,"missingOnly":false,
        "folders": (0..3).map(|i| Url::from_directory_path(dirs.file(&i.to_string())).unwrap().to_string()).collect::<Vec<_>>(),
        "expect": {"a": saved["entries"][0]["records"]}})
    .to_string();
    let run = || apply(None, &input, &AtomicBool::new(false), |_| {});
    fs::write(dirs.file("1/a"), "arrived").unwrap();
    assert!(super::apply::is_stale(&run().unwrap_err()));
    assert!(!dirs.file("2/a").exists());
    fs::remove_file(dirs.file("1/a")).unwrap();
    run().unwrap();
    assert_eq!(fs::read(dirs.file("2/a")).unwrap(), b"a");
}
