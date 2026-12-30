use qtbridge::{QmlObject, qobject};
use serde_json::{Value, json};
use std::path::{Path, PathBuf};
use std::sync::mpsc;
use sysinfo::{DiskRefreshKind, Disks};
use url::Url;

#[derive(Default)]
pub struct Places {
    snapshot: String,
    refreshing: bool,
    scans: Option<mpsc::Sender<String>>,
}

#[qobject(Singleton)]
impl Places {
    qproperty!("snapshot", Read = snapshot, Notify = updated);

    #[qsignal]
    fn updated(&mut self);

    #[qsignal]
    fn scanned(&mut self, location: String, folders: String);

    // One worker bounds concurrency when several sidebar roots appear at once.
    #[qslot]
    fn scan(&mut self, location: String) {
        if self.scans.is_none() {
            let (tx, rx) = mpsc::channel::<String>();
            self.scans = Some(tx);
            let handle = self.get_thread_handle();
            std::thread::spawn(move || {
                for location in rx {
                    let folders = child_folders(&location)
                        .map(|children| Value::Array(children).to_string())
                        .unwrap_or_else(|| "null".into());
                    handle.invoke_mut(move |places| places.scanned(location, folders));
                }
            });
        }
        if let Some(tx) = &self.scans {
            let _ = tx.send(location);
        }
    }

    fn snapshot(&self) -> String {
        self.snapshot.clone()
    }

    #[qslot]
    fn refresh(&mut self) {
        if self.refreshing {
            return;
        }
        self.refreshing = true;
        let handle = self.get_thread_handle();
        std::thread::spawn(move || {
            let snapshot =
                json!({"folders": user_folders(), "drives": mounted_storage(false)}).to_string();
            handle.invoke_mut(move |places| {
                places.refreshing = false;
                if places.snapshot != snapshot {
                    places.snapshot = snapshot;
                    places.updated();
                }
            });
        });
    }
}

fn file_url(path: &Path) -> Option<String> {
    Url::from_file_path(path).ok().map(Into::into)
}

fn child_folders(location: &str) -> Option<Vec<Value>> {
    let path = super::files::local_path(location).ok()?;
    let mut folders: Vec<_> = std::fs::read_dir(path)
        .ok()?
        .flatten()
        .filter_map(|entry| {
            // Don't follow directory symlinks back into an ancestor of this branch.
            if !entry.file_type().ok()?.is_dir() {
                return None;
            }
            let name = entry.file_name().to_string_lossy().into_owned();
            if name.starts_with(['.', '$']) || name == "System Volume Information" {
                return None;
            }
            Some((name, file_url(&entry.path())?))
        })
        .collect();
    folders.sort_by_cached_key(|(name, _)| name.to_lowercase());
    Some(
        folders
            .into_iter()
            .map(|(name, url)| json!({"name": name, "url": url}))
            .collect(),
    )
}

fn user_folders() -> Vec<Value> {
    let mut paths = Vec::<PathBuf>::new();
    [
        ("home", dirs::home_dir()),
        ("desktop", dirs::desktop_dir()),
        ("documents", dirs::document_dir()),
        ("downloads", dirs::download_dir()),
        ("pictures", dirs::picture_dir()),
        ("videos", dirs::video_dir()),
        ("music", dirs::audio_dir()),
    ]
    .into_iter()
    .filter_map(|(kind, path)| {
        let path = path?;
        if paths.contains(&path) || !path.is_dir() {
            return None;
        }
        let url = file_url(&path)?;
        paths.push(path);
        Some(json!({"kind": kind, "url": url}))
    })
    .collect()
}

#[cfg(target_os = "linux")]
fn visible_device(mount: &Path, source: &Path) -> bool {
    mount == Path::new("/")
        || (source.starts_with("/dev") && !mount.starts_with("/boot") && !mount.starts_with("/efi"))
}

fn device_label(mount: &Path) -> String {
    #[cfg(target_os = "linux")]
    if mount == Path::new("/") {
        let release = std::fs::read_to_string("/etc/os-release").unwrap_or_default();
        return release
            .lines()
            .find_map(|line| line.strip_prefix("PRETTY_NAME="))
            .unwrap_or_default()
            .trim_matches(['"', '\''])
            .to_owned();
    }
    mount
        .file_name()
        .unwrap_or(mount.as_os_str())
        .to_string_lossy()
        .into_owned()
}

pub(crate) fn mounted_storage(with_capacity: bool) -> Vec<Value> {
    let mut refresh = DiskRefreshKind::nothing();
    if with_capacity {
        refresh = refresh.with_storage();
    }
    let disks = Disks::new_with_refreshed_list_specifics(refresh);
    let mut mounts: Vec<_> = disks.iter().collect();
    mounts.sort_by_key(|disk| disk.mount_point());
    mounts.dedup_by_key(|disk| disk.mount_point());
    #[cfg(target_os = "linux")]
    let mut devices = std::collections::HashSet::new();
    mounts
        .into_iter()
        .filter_map(|disk| {
            let mount = disk.mount_point();
            #[cfg(target_os = "linux")]
            if !visible_device(mount, Path::new(disk.name())) {
                return None;
            }
            // Bind mounts may point at individual files rather than browsable directories.
            if !mount.is_dir() {
                return None;
            }
            // The root sorts first, so Btrfs subvolumes never replace the system drive.
            #[cfg(target_os = "linux")]
            if !devices.insert(disk.name()) {
                return None;
            }
            let url = file_url(mount)?;
            let mut drive = json!({
                "url": url,
                "path": mount.to_string_lossy(),
                "name": device_label(mount),
                "removable": disk.is_removable(),
            });
            if with_capacity && disk.total_space() > 0 {
                drive["total"] = json!(disk.total_space());
                drive["free"] = json!(disk.available_space());
            }
            Some(drive)
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn scans_one_level_and_refreshes_on_demand() {
        let root = std::env::temp_dir().join(format!("fartools-places-{}", std::process::id()));
        std::fs::create_dir(&root).unwrap();
        let child = root.join("a #1");
        std::fs::create_dir_all(child.join("Nested")).unwrap();
        std::fs::create_dir(root.join("Beta")).unwrap();
        std::fs::create_dir(root.join(".hidden")).unwrap();
        std::fs::write(root.join("note.txt"), "").unwrap();
        let children = child_folders(&file_url(&root).unwrap()).unwrap();
        assert_eq!(children.len(), 2);
        assert_eq!(children[0]["name"], "a #1");
        let url = children[0]["url"].as_str().unwrap();
        assert_eq!(child_folders(url).unwrap()[0]["name"], "Nested");
        std::fs::remove_dir(child.join("Nested")).unwrap();
        assert!(child_folders(url).unwrap().is_empty());
        std::fs::remove_dir_all(&root).unwrap();
        assert!(child_folders(url).is_none());
    }

    #[test]
    fn file_urls_preserve_special_characters() {
        let path = std::env::temp_dir().join("USB #1 100%");
        let url = file_url(&path).unwrap();
        assert!(url.ends_with("USB%20%231%20100%25"));
        assert_eq!(Url::parse(&url).unwrap().to_file_path().unwrap(), path);
    }

    #[cfg(target_os = "linux")]
    #[test]
    fn excludes_boot_and_virtual_mounts_but_keeps_data_partitions() {
        let device = Path::new("/dev/nvme0n1p2");
        assert!(visible_device(Path::new("/"), device));
        assert!(visible_device(Path::new("/mnt/Storage"), device));
        assert!(visible_device(Path::new("/run/media/user/USB"), device));
        assert!(!visible_device(Path::new("/boot/efi"), device));
        assert!(!visible_device(Path::new("/efi"), device));
        assert!(!visible_device(Path::new("/var/cache"), Path::new("tmpfs")));
    }

    #[test]
    fn mounted_directories_are_sorted_and_unique() {
        let drives = mounted_storage(false);

        let paths: Vec<_> = drives
            .iter()
            .map(|drive| {
                let url = Url::parse(drive["url"].as_str().unwrap()).unwrap();
                url.to_file_path().unwrap()
            })
            .collect();
        assert!(paths.windows(2).all(|pair| pair[0] < pair[1]));
    }
}
