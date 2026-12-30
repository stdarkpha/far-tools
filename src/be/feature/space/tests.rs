use super::*;

#[test]
fn sums_children_without_following_links() {
    let tmp = tempfile::tempdir().unwrap();
    let dir = tmp.path();
    fs::create_dir_all(dir.join("big/nested")).unwrap();
    fs::write(dir.join("big/a.bin"), vec![1; 300_000]).unwrap();
    fs::write(dir.join("big/nested/b.bin"), vec![1; 300_000]).unwrap();
    fs::write(dir.join("small #1.TXT"), vec![1; 100_000]).unwrap();
    #[cfg(unix)]
    {
        std::os::unix::fs::symlink(dir, dir.join("big/loop")).unwrap();
        std::os::unix::fs::symlink(dir.join("big"), dir.join("alias")).unwrap();
        fs::hard_link(dir.join("big/a.bin"), dir.join("big/again.bin")).unwrap();
    }
    let url: String = Url::from_file_path(dir).unwrap().into();
    let mut seen = Vec::new();
    let report = measure(&url, &[], &AtomicBool::new(false), |d, t| seen.push((d, t))).unwrap();
    let names: Vec<_> = report.items.iter().map(|i| i.name.as_str()).collect();
    assert_eq!(names, ["big", "small #1.TXT"]);
    assert!(report.items[0].dir && !report.items[1].dir);
    assert_eq!(report.items[1].ext, "txt");
    assert!((600_000..800_000).contains(&report.items[0].size));
    assert_eq!(report.skipped, 0);

    let total = seen.last().unwrap().1;
    assert_eq!(seen, (0..=total).map(|d| (d, total)).collect::<Vec<_>>());

    let only = [report.items[1].url.clone()];
    let limited = measure(&url, &only, &AtomicBool::new(false), |_, _| {}).unwrap();
    assert_eq!(limited.items.len(), 1);
    assert_eq!(limited.items[0].name, "small #1.TXT");

    // Search results may span folders and share names with unselected siblings.
    fs::write(dir.join("b.bin"), "decoy").unwrap();
    let nested: String = Url::from_file_path(dir.join("big/nested/b.bin"))
        .unwrap()
        .into();
    let spread = [only[0].clone(), nested.clone()];
    let spread = measure(&url, &spread, &AtomicBool::new(false), |_, _| {}).unwrap();
    assert_eq!(spread.items.len(), 2);
    assert_eq!(spread.items[0].url, nested);

    assert!(measure(&url, &[], &AtomicBool::new(true), |_, _| {}).is_none());
    let missing = measure(
        &format!("{url}/missing"),
        &[],
        &AtomicBool::new(false),
        |_, _| {},
    )
    .unwrap();
    assert!(missing.error.is_some() && missing.items.is_empty());
}
