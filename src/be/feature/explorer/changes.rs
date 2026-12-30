use super::{
    Action, Request, Version, check, inspect, location, newest, overlaps, relative, stream,
};
use std::{
    collections::BTreeMap,
    fs,
    io::{self, Write},
    path::{Path, PathBuf},
    sync::atomic::AtomicBool,
};

struct Item {
    destination: PathBuf,
    versions: Vec<Version>,
}

fn vacant(path: &Path) -> io::Result<()> {
    if inspect(path)?.is_some() {
        return Err(io::Error::new(
            io::ErrorKind::AlreadyExists,
            format!("Already exists: {}", path.display()),
        ));
    }
    Ok(())
}

fn prepare(roots: &[PathBuf], req: &Request, flag: &AtomicBool) -> io::Result<Vec<Item>> {
    if req.paths.is_empty() {
        return Err(io::Error::other("Nothing selected"));
    }
    let mut items = Vec::<Item>::new();
    for path in &req.paths {
        check(flag)?;
        let sources = if req.action == Action::Import {
            vec![location(path)?]
        } else {
            let rel = relative(path)?;
            roots.iter().map(|root| root.join(rel)).collect()
        };
        let name = sources[0]
            .file_name()
            .ok_or_else(|| io::Error::other("Cannot transfer a filesystem root"))?;
        let destination = Path::new(&req.folder).join(name);
        if req.action != Action::Remove {
            if items.iter().any(|item| item.destination == destination) {
                return Err(io::Error::other("Duplicate destination name"));
            }
            for root in roots {
                let target = root.join(&destination);
                vacant(&target)?;
                if sources.iter().any(|src| overlaps(src, &target)) {
                    return Err(io::Error::other("Cannot paste into the source"));
                }
            }
        }
        let mut versions = Vec::new();
        for (source, path) in sources.into_iter().enumerate() {
            if let Some(meta) = inspect(&path)? {
                if items
                    .iter()
                    .flat_map(|i| &i.versions)
                    .any(|v| overlaps(&v.path, &path))
                {
                    return Err(io::Error::other("Overlapping selections"));
                }
                versions.push(Version { source, path, meta });
            }
        }
        if versions.is_empty() {
            return Err(io::Error::other(format!("Missing source: {path}")));
        }
        items.push(Item {
            destination,
            versions,
        });
    }

    // Build the whole union before writing. Reverse order is then safe for rmdir.
    let mut index = 0;
    while index < items.len() {
        check(flag)?;
        let item = &items[index];
        let dir = item.versions[0].meta.is_dir();
        let mut children = BTreeMap::<PathBuf, Vec<Version>>::new();
        for v in &item.versions {
            if v.meta.is_dir() != dir {
                return Err(io::Error::other(format!(
                    "File/folder collision: {}",
                    v.path.display()
                )));
            }
            if dir {
                v.verify()?;
                for child in fs::read_dir(&v.path)? {
                    check(flag)?;
                    let child = child?;
                    let path = child.path();
                    let meta = child.metadata()?;
                    if !meta.is_dir() && !meta.is_file() {
                        return Err(io::Error::other(format!(
                            "Symlink or special file: {}",
                            path.display()
                        )));
                    }
                    children
                        .entry(item.destination.join(child.file_name()))
                        .or_default()
                        .push(Version {
                            source: v.source,
                            path,
                            meta,
                        });
                }
            }
        }
        items.extend(children.into_iter().map(|(destination, versions)| Item {
            destination,
            versions,
        }));
        index += 1;
    }
    Ok(items)
}

fn copy_file(v: &Version, target: &Path, flag: &AtomicBool) -> io::Result<()> {
    let mut stage = tempfile::NamedTempFile::new_in(target.parent().unwrap())?;
    stream(v, flag, |bytes| stage.write_all(bytes))?;
    stage.as_file().set_modified(v.meta.modified()?)?;
    stage.as_file().sync_all()?;
    check(flag)?;
    vacant(target)?;
    stage.persist_noclobber(target).map_err(|e| e.error)?;
    Ok(())
}

pub(super) fn apply(roots: &[PathBuf], req: &Request, flag: &AtomicBool) -> io::Result<()> {
    let items = if req.action == Action::Mkdir {
        let [name] = req.paths.as_slice() else {
            return Err(io::Error::other("Expected one folder name"));
        };
        if relative(name)?.components().count() != 1 {
            return Err(io::Error::other("Expected a single name"));
        }
        for root in roots {
            vacant(&root.join(&req.folder).join(name))?;
        }
        Vec::new()
    } else {
        prepare(roots, req, flag)?
    };

    commit(roots, req, &items, flag)
}

fn commit(roots: &[PathBuf], req: &Request, items: &[Item], flag: &AtomicBool) -> io::Result<()> {
    if req.action != Action::Remove {
        for (source, root) in roots.iter().enumerate() {
            check(flag)?;
            let folder = root.join(&req.folder);
            if inspect(&folder)?.is_none() {
                fs::create_dir_all(&folder)?;
            }
            if req.action == Action::Mkdir {
                fs::create_dir(folder.join(&req.paths[0]))?;
            }
            for item in items {
                check(flag)?;
                let target = root.join(&item.destination);
                vacant(&target)?;
                // Preserve local differences, filling only absent versions from the union.
                let v = item
                    .versions
                    .iter()
                    .find(|v| v.source == source)
                    .unwrap_or_else(|| newest(&item.versions));
                if v.meta.is_dir() {
                    fs::create_dir(target)?;
                } else {
                    copy_file(v, &target, flag)?;
                }
            }
        }
    }
    if matches!(req.action, Action::Cut | Action::Remove) {
        // Never delete a source until every destination has committed successfully.
        for v in items.iter().flat_map(|item| &item.versions) {
            check(flag)?;
            v.verify()?;
        }
        for item in items.iter().rev() {
            for v in &item.versions {
                check(flag)?;
                if v.meta.is_dir() {
                    // Do not recursively delete arrivals that were not in the plan.
                    inspect(&v.path)?;
                    fs::remove_dir(&v.path)?;
                } else {
                    v.verify()?;
                    fs::remove_file(&v.path)?;
                }
            }
        }
    }
    Ok(())
}

#[test]
fn late_collision_keeps_all_cut_sources() {
    let tmp = tempfile::tempdir().unwrap();
    let roots = [tmp.path().join("one"), tmp.path().join("two")];
    for root in &roots {
        fs::create_dir_all(root.join("out")).unwrap();
        fs::write(root.join("file"), "original").unwrap();
    }
    let req = Request {
        roots: vec![],
        folder: "out".into(),
        action: Action::Cut,
        paths: vec!["file".into()],
        hash: false,
        expect: vec![],
    };
    let flag = AtomicBool::new(false);
    let items = prepare(&roots, &req, &flag).unwrap();
    fs::write(roots[1].join("out/file"), "arrival").unwrap();
    assert!(commit(&roots, &req, &items, &flag).is_err());
    assert_eq!(fs::read(roots[0].join("out/file")).unwrap(), b"original");
    assert_eq!(fs::read(roots[1].join("out/file")).unwrap(), b"arrival");
    for root in roots {
        assert_eq!(fs::read(root.join("file")).unwrap(), b"original");
    }
}

#[cfg(unix)]
#[test]
fn cut_rejects_changed_source_even_with_restored_mtime() {
    let tmp = tempfile::tempdir().unwrap();
    let roots = [tmp.path().to_owned()];
    let path = tmp.path().join("file");
    fs::write(&path, "before").unwrap();
    let req = Request {
        roots: vec![],
        folder: "out".into(),
        action: Action::Cut,
        paths: vec!["file".into()],
        hash: false,
        expect: vec![],
    };
    let flag = AtomicBool::new(false);
    let items = prepare(&roots, &req, &flag).unwrap();
    let original = &items[0].versions[0].meta;
    std::thread::sleep(std::time::Duration::from_millis(20));
    fs::write(&path, "edited").unwrap();
    fs::File::open(&path)
        .unwrap()
        .set_modified(original.modified().unwrap())
        .unwrap();
    assert!(commit(&roots, &req, &items, &flag).is_err());
    assert_eq!(fs::read(path).unwrap(), b"edited");
    assert_eq!(fs::read_dir(tmp.path().join("out")).unwrap().count(), 0);
}
