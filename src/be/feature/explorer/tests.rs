use super::*;
use serde_json::Value;
use std::time::Duration;

struct Binding {
    tmp: tempfile::TempDir,
    roots: Vec<PathBuf>,
}

fn url(path: &Path) -> String {
    Url::from_file_path(path).unwrap().into()
}

impl Binding {
    fn new() -> Self {
        let tmp = tempfile::tempdir().unwrap();
        let roots = ["first", "second", "third"]
            .map(|name| tmp.path().join(name))
            .to_vec();
        for root in &roots {
            fs::create_dir(root).unwrap();
        }
        Self { tmp, roots }
    }

    fn request(&self, action: &str, folder: &str, paths: &[&str]) -> Value {
        json!({"roots": self.roots.iter().map(|p| url(p)).collect::<Vec<_>>(), "folder":folder, "action":action,"paths":paths,"hash":false})
    }

    fn run(&self, action: &str, folder: &str, paths: &[&str]) -> io::Result<Value> {
        run(self.request(action, folder, paths))
    }
}

fn run(req: Value) -> io::Result<Value> {
    Ok(serde_json::from_str(&execute(
        &req.to_string(),
        &AtomicBool::new(false),
    )?)?)
}

#[test]
fn immediate_union_newest_hash_and_urls() {
    let b = Binding::new();
    let mut urls = Vec::new();
    for (i, root) in b.roots[..2].iter().enumerate() {
        fs::create_dir_all(root.join("sub/empty")).unwrap();
        let path = root.join("sub/a #");
        let mut file = File::create(&path).unwrap();
        use std::io::Write;
        file.write_all(if i == 0 { b"old" } else { b"new!" })
            .unwrap();
        file.set_modified(UNIX_EPOCH + Duration::from_secs(100 + i as u64))
            .unwrap();
        urls.push(url(&path));
    }
    assert_eq!(
        b.run("list", "", &[]).unwrap()["entries"]
            .as_array()
            .unwrap()
            .len(),
        1
    );
    let mut req = b.request("list", "sub", &[]);
    assert_eq!(run(req.clone()).unwrap()["entries"][0]["hash"], "");
    req["hash"] = json!(true);
    let rows = run(req).unwrap()["entries"].clone();
    assert_eq!(rows.as_array().unwrap().len(), 2);
    assert_eq!(
        rows[0],
        json!({"name":"a #","path":"sub/a #","dir":false,"size":4,"mtime":101000,"source":1,"urls":urls,"hash":format!("{:016x}",xxhash_rust::xxh3::xxh3_64(b"new!"))})
    );
    assert_eq!(rows[1]["dir"], true);
    assert_eq!(rows[1]["size"], 0);
    assert_eq!(rows[1]["hash"], "");
    assert!(!b.roots[2].join("sub").exists());
}

#[test]
fn copy_then_cut_preserves_divergent_versions_and_fills_gaps() {
    let b = Binding::new();
    for (i, root) in b.roots[..2].iter().enumerate() {
        fs::create_dir_all(root.join("tree/nested")).unwrap();
        let path = root.join("tree/nested/file");
        fs::write(&path, [i as u8]).unwrap();
        File::open(path)
            .unwrap()
            .set_modified(UNIX_EPOCH + Duration::from_secs(100 + i as u64))
            .unwrap();
    }
    fs::create_dir(b.roots[0].join("tree/empty")).unwrap();
    fs::write(b.roots[1].join("tree/only"), "single").unwrap();
    assert_eq!(b.run("copy", "new/sub", &["tree"]).unwrap(), json!({}));
    b.run("cut", "final", &["new/sub/tree"]).unwrap();
    for (i, root) in b.roots.iter().enumerate() {
        assert_eq!(
            fs::read(root.join("final/tree/nested/file")).unwrap(),
            [i.min(1) as u8]
        );
        assert!(root.join("final/tree/empty").is_dir());
        assert_eq!(fs::read(root.join("final/tree/only")).unwrap(), b"single");
        assert!(!root.join("new/sub/tree").exists());
    }
    assert!(!b.roots[2].join("tree").exists());
    b.run("remove", "", &["tree", "final/tree"]).unwrap();
    for root in &b.roots {
        assert!(!root.join("tree").exists());
        assert!(!root.join("final/tree").exists());
    }
}

#[test]
fn import_and_mkdir_preflight() {
    let b = Binding::new();
    let external = b.tmp.path().join("external #");
    fs::create_dir_all(external.join("nested/empty")).unwrap();
    fs::write(external.join("nested/data"), "data").unwrap();
    b.run("mkdir", "", &["folder"]).unwrap();
    b.run("import", "folder", &[&url(&external)]).unwrap();
    assert!(b.run("import", "folder", &[&url(&external)]).is_err());
    for root in &b.roots {
        assert!(root.join("folder/external #/nested/empty").is_dir());
        assert_eq!(
            fs::read(root.join("folder/external #/nested/data")).unwrap(),
            b"data"
        );
    }
    assert!(external.join("nested/data").exists());
    fs::create_dir(b.roots[2].join("taken")).unwrap();
    assert!(b.run("mkdir", "", &["taken"]).is_err());
    assert!(!b.roots[0].join("taken").exists());
}

#[test]
fn rejects_unsafe_requests_before_writing() {
    let b = Binding::new();
    let root = &b.roots[0];
    fs::create_dir_all(root.join("dir/sub")).unwrap();
    for bad in [
        ".", "..", "a/../b", "a//b", "/tmp", "a\\b", "a/.", "C:/path",
    ] {
        assert!(b.run("list", bad, &[]).is_err());
        assert!(b.run("remove", "", &[bad]).is_err());
    }
    for paths in [vec![], vec![""], vec!["a/b"], vec!["a", "b"]] {
        assert!(b.run("mkdir", "", &paths).is_err());
    }
    for other in [root.clone(), root.join("dir"), root.join("missing")] {
        let mut req = b.request("mkdir", "", &["new"]);
        req["roots"] = json!([url(root), url(&other)]);
        assert!(run(req).is_err());
    }
    assert!(b.run("cut", "dir/sub", &["dir"]).is_err());
    assert!(b.run("cut", "out", &["dir", "dir/sub"]).is_err());
    assert!(b.run("cut", "out", &["dir", "missing"]).is_err());
    assert!(
        b.run("import", "out", &["https://example.org/file"])
            .is_err()
    );
    assert!(!root.join("out").exists());
    assert!(root.join("dir/sub").is_dir());
    fs::write(b.roots[1].join("dir"), "conflict").unwrap();
    assert!(b.run("list", "", &[]).is_err());
    assert!(b.run("cut", "out", &["dir"]).is_err());
}

#[cfg(unix)]
#[test]
fn refuses_links_in_roots_sources_and_destinations() {
    use std::os::unix::fs::symlink;
    let b = Binding::new();
    let root = &b.roots[0];
    fs::create_dir(root.join("dir")).unwrap();
    symlink(&b.roots[1], root.join("dir/link")).unwrap();
    fs::write(b.roots[1].join("data"), "safe").unwrap();
    assert!(b.run("remove", "", &["dir"]).is_err());
    assert!(b.run("remove", "", &["dir/link/data"]).is_err());
    assert!(b.run("copy", "dir/link", &["data"]).is_err());
    assert!(
        b.run("import", "out", &[&url(&root.join("dir/link/data"))])
            .is_err()
    );
    let mut req = b.request("list", "", &[]);
    req["roots"] = json!([url(&root.join("dir/link"))]);
    assert!(run(req).is_err());
    assert_eq!(fs::read(b.roots[1].join("data")).unwrap(), b"safe");
}

#[test]
fn cancellation_interrupts_stream_and_blocks_mutation() {
    let b = Binding::new();
    let path = b.roots[0].join("large");
    fs::write(&path, vec![0; 100000]).unwrap();
    let v = Version {
        source: 0,
        meta: path.metadata().unwrap(),
        path,
    };
    let flag = AtomicBool::new(false);
    assert!(
        stream(&v, &flag, |_| {
            flag.store(true, Ordering::Relaxed);
            Ok(())
        })
        .is_err()
    );
    assert!(execute(&b.request("remove", "", &["large"]).to_string(), &flag).is_err());
    assert!(v.path.exists());
}

#[test]
fn folder_papers_count_distinct_direct_files_up_to_three() {
    let b = Binding::new();
    for root in &b.roots {
        fs::create_dir_all(root.join("folder/sub")).unwrap();
        fs::write(root.join("folder/sub/nested"), []).unwrap();
    }
    let count = || {
        b.run("list", "", &[]).unwrap()["entries"][0]["papers"]
            .as_u64()
            .unwrap()
    };
    assert_eq!(count(), 0);
    for root in &b.roots {
        fs::write(root.join("folder/shared"), []).unwrap();
    }
    assert_eq!(count(), 1);
    for (i, root) in b.roots.iter().enumerate() {
        fs::write(root.join(format!("folder/{i}")), []).unwrap();
        assert_eq!(count(), (i as u64 + 2).min(3));
    }
}
