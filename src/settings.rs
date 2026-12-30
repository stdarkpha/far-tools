//! The app was called FarToolkit. Its settings are copied once to the new name.
use std::{fs, io, path::Path};

// ponytail: one-time copy; delete this file once nobody updates from FarToolkit.
pub fn adopt_old() {
    if let Some(config) = dirs::config_local_dir()
        && let Err(e) = adopt(&config)
    {
        eprintln!("Could not copy FarToolkit settings: {e}");
    }
}

fn adopt(config: &Path) -> io::Result<()> {
    let (old, new) = (config.join("FarToolkit"), config.join("FarTools"));
    if new.exists() || !old.is_dir() {
        return Ok(());
    }
    fs::create_dir(&new)?;
    for entry in fs::read_dir(old)? {
        let entry = entry?;
        if entry.file_type()?.is_file() {
            fs::copy(entry.path(), new.join(entry.file_name()))?;
        }
    }
    Ok(())
}

#[test]
fn copies_once_and_keeps_the_original() {
    let dir = tempfile::tempdir().unwrap();
    let file = |app: &str| dir.path().join(app).join("appearance.ini");
    fs::create_dir(dir.path().join("FarToolkit")).unwrap();
    fs::write(file("FarToolkit"), "old").unwrap();
    adopt(dir.path()).unwrap();
    assert_eq!(fs::read_to_string(file("FarTools")).unwrap(), "old");
    fs::write(file("FarTools"), "new").unwrap();
    adopt(dir.path()).unwrap();
    assert_eq!(fs::read_to_string(file("FarTools")).unwrap(), "new");
    assert_eq!(fs::read_to_string(file("FarToolkit")).unwrap(), "old");
}
