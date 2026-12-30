use super::*;
use url::Url;

fn request(dir: &Path, names: &[(&str, &str)]) -> Request {
    Request {
        files: names
            .iter()
            .map(|(from, to)| Item {
                url: Url::from_file_path(dir.join(from)).unwrap().into(),
                name: (*to).into(),
                dirs: vec![],
            })
            .collect(),
        target: String::new(),
        copy: false,
        expect: vec![],
    }
}

fn read(dir: &Path, name: &str) -> String {
    fs::read_to_string(dir.join(name)).unwrap()
}

#[test]
fn swaps_chains_and_reverts() {
    let tmp = tempfile::tempdir().unwrap();
    let dir = tmp.path();
    for name in ["a", "b", "c #1"] {
        fs::write(dir.join(name), name).unwrap();
    }
    let (count, moves) = apply(&request(dir, &[("a", "b"), ("b", "a"), ("c #1", "d")])).unwrap();
    assert_eq!(count, 3);
    assert_eq!(
        (read(dir, "a"), read(dir, "b"), read(dir, "d")),
        ("b".into(), "a".into(), "c #1".into())
    );
    assert_eq!(fs::read_dir(dir).unwrap().count(), 3);
    replay(&reversed(&moves)).unwrap();
    for name in ["a", "b", "c #1"] {
        assert_eq!(read(dir, name), name);
    }
}

#[test]
fn never_overwrites_and_rolls_back() {
    let tmp = tempfile::tempdir().unwrap();
    let dir = tmp.path();
    for name in ["a", "b", "keep"] {
        fs::write(dir.join(name), name).unwrap();
    }
    assert!(apply(&request(dir, &[("a", "x"), ("b", "keep")])).is_err());
    assert!(apply(&request(dir, &[("a", "x"), ("b", "x")])).is_err());
    for bad in ["", ".", "..", "../x", "x/y", "/x", "x/"] {
        assert!(apply(&request(dir, &[("a", bad)])).is_err(), "{bad}");
    }
    // A file arriving after the checks.
    let moves = vec![
        (dir.join("a"), dir.join("x")),
        (dir.join("b"), dir.join("keep")),
    ];
    assert!(replay(&moves).is_err());
    assert_eq!(fs::read_dir(dir).unwrap().count(), 3);
    for name in ["a", "b", "keep"] {
        assert_eq!(read(dir, name), name);
    }
}

#[test]
fn copies_and_moves_into_subfolders() {
    let tmp = tempfile::tempdir().unwrap();
    let dir = tmp.path();
    fs::write(dir.join("a"), "a").unwrap();
    let mut req = request(dir, &[("a", "z")]);
    req.target = Url::from_file_path(dir.join("out")).unwrap().into();
    req.files[0].dirs = vec!["sub".into()];
    req.copy = true;
    assert!(apply(&req).unwrap().1.is_empty());
    assert_eq!(read(dir, "out/sub/z") + &read(dir, "a"), "aa");
    assert!(apply(&req).is_err());
    req.copy = false;
    req.files[0].name = "y".into();
    let (_, moves) = apply(&req).unwrap();
    assert!(!dir.join("a").exists());
    replay(&reversed(&moves)).unwrap();
    assert_eq!(read(dir, "a"), "a");
}
