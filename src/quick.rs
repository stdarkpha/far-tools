use crate::be::utils::files::{Listed, local_path, unchanged, unix_ms};
use qtbridge::{QmlObject, qobject};
use serde_json::{Value, json};
use std::{
    fs, io,
    path::{Path, PathBuf},
    sync::mpsc,
    thread,
};

const MAX_BYTES: usize = 64 * 1024;
const MAX_ITEMS: usize = 1024;
const TOO_LARGE: &str = "Selection is too large";

fn failure(message: &str) -> Value {
    json!({"kind":"error", "count":0, "ext":"", "error":message})
}

fn classify(paths: &[PathBuf]) -> io::Result<Snapshot> {
    let mut files = 0;
    let mut common = String::new();
    let mut listed = Vec::with_capacity(paths.len());
    for path in paths {
        let meta = fs::symlink_metadata(path)?;
        listed.push(Listed {
            urls: vec![file_url(path)?],
            size: meta.is_file().then(|| meta.len()),
            mtime: unix_ms(meta.modified()),
        });
        if meta.is_dir() {
            continue;
        }
        if !meta.is_file() {
            return Err(io::Error::other("Expected a regular file or folder"));
        }
        let mut ext = path
            .extension()
            .and_then(|s| s.to_str())
            .unwrap_or_default()
            .to_lowercase();
        if ext == "jpeg" {
            ext = "jpg".into();
        }
        if files == 0 {
            common = ext;
        } else if common != ext {
            common.clear();
        }
        files += 1;
    }
    let count = paths.len();
    let kind = match files {
        _ if count == 0 => "empty",
        0 => "folders",
        n if n == count => "files",
        _ => "mixed",
    };
    if kind != "files" {
        common.clear();
    }
    let urls: Vec<_> = listed.iter().map(|item| &item.urls[0]).collect();
    let folder = paths
        .first()
        .and_then(|path| path.parent())
        .map(file_url)
        .transpose()?;
    let report = json!({"kind":kind, "count":count, "ext":common, "urls":urls, "folder":folder});
    Ok(Snapshot { report, listed })
}

fn file_url(path: &Path) -> io::Result<String> {
    url::Url::from_file_path(path)
        .map(String::from)
        .map_err(|()| io::Error::other("Expected an absolute path"))
}

struct Snapshot {
    report: Value,
    listed: Vec<Listed>,
}

#[derive(Default)]
struct Session {
    id: u32,
    current: Option<Snapshot>,
}

impl Session {
    fn select(&mut self, request: Request) -> Value {
        self.id = self.id.wrapping_add(1);
        self.current = None;
        match request.snapshot() {
            Ok(snapshot) => {
                let mut report = snapshot.report.clone();
                report["id"] = json!(self.id);
                self.current = Some(snapshot);
                report
            }
            Err(e) => failure(&e.to_string()),
        }
    }

    fn verify(&mut self, id: u32) -> Value {
        if id == self.id
            && let Some(mut snapshot) = self.current.take()
            && unchanged(&snapshot.listed)
        {
            snapshot.report["expect"] = json!(snapshot.listed);
            return snapshot.report;
        }
        failure("Selection changed or expired. Select the items again.")
    }
}

fn dropped(input: &str) -> io::Result<Vec<PathBuf>> {
    if input.len() > MAX_BYTES {
        return Err(io::Error::other(TOO_LARGE));
    }
    let urls: Vec<String> = serde_json::from_str(input)?;
    if urls.len() > MAX_ITEMS {
        return Err(io::Error::other(TOO_LARGE));
    }
    urls.iter().map(|url| local_path(url)).collect()
}

enum Request {
    Restore,
    Drop(String),
    Verify(u32),
    #[cfg(target_os = "linux")]
    Wheel(Vec<u8>),
    #[cfg(any(windows, test))]
    Explorer(Vec<u8>),
}

// NUL-terminated UTF-8 paths from the Explorer hook.
#[cfg(any(windows, test))]
fn explorer_paths(bytes: &[u8]) -> io::Result<Vec<PathBuf>> {
    if bytes.len() > MAX_BYTES {
        return Err(io::Error::other(TOO_LARGE));
    }
    bytes
        .split_inclusive(|b| *b == 0)
        .enumerate()
        .map(|(index, part)| {
            part.strip_suffix(&[0])
                .filter(|p| index < MAX_ITEMS && !p.is_empty())
                .and_then(|p| std::str::from_utf8(p).ok())
                .map(PathBuf::from)
                .ok_or_else(|| io::Error::other("Invalid wheel selection"))
        })
        .collect()
}

impl Request {
    fn snapshot(self) -> io::Result<Snapshot> {
        let paths = match self {
            Self::Restore | Self::Verify(_) => unreachable!(),
            Self::Drop(input) => dropped(&input),
            #[cfg(target_os = "linux")]
            Self::Wheel(bytes) => linux::decode(&bytes),
            #[cfg(any(windows, test))]
            Self::Explorer(bytes) => explorer_paths(&bytes),
        };
        classify(&paths?)
    }
}

#[derive(Default)]
pub struct QuickTools {
    requests: Option<mpsc::SyncSender<Request>>,
}

#[qobject(Singleton, ConvertToCamelCase)]
impl QuickTools {
    #[qsignal]
    fn selection_ready(&mut self, json: String);

    #[qsignal]
    fn verified(&mut self, id: u32, json: String);

    #[qslot]
    fn verify(&mut self, id: u32) -> bool {
        self.requests
            .as_ref()
            .is_some_and(|tx| tx.try_send(Request::Verify(id)).is_ok())
    }

    #[qslot]
    fn layer_supported(&self) -> bool {
        #[cfg(wheel_wayland)]
        {
            unsafe extern "C" {
                fn wheel_layer_supported() -> bool;
            }
            // SAFETY: QML invokes this slot on the live Qt GUI thread.
            unsafe { wheel_layer_supported() }
        }
        #[cfg(not(wheel_wayland))]
        false
    }

    #[qslot]
    fn install_wheel_mask(&self) {
        #[cfg(wheel_wayland)]
        {
            unsafe extern "C" {
                fn wheel_install_mask();
            }
            // SAFETY: Qt owns the window and calls this on its GUI thread.
            unsafe { wheel_install_mask() }
        }
    }

    #[qslot]
    fn place_at_cursor(&self, _title: String) {
        #[cfg(windows)]
        win::place(&_title);
    }

    #[qslot]
    fn preview(&mut self) {
        self.select_urls("[]".into());
    }

    #[qslot]
    fn start_hidden(&self) -> bool {
        let flag = if cfg!(windows) { "--tray" } else { "--wheel" };
        cfg!(any(target_os = "linux", windows))
            && std::env::args_os().nth(1).is_some_and(|a| a == flag)
    }

    #[qslot]
    fn start(&mut self) {
        if self.requests.is_some() {
            return;
        }
        let (tx, rx) = mpsc::sync_channel::<Request>(8);
        let handle = self.get_thread_handle();
        #[cfg(wheel_wayland)]
        let layer = self.layer_supported();
        thread::spawn(move || {
            let mut session = Session::default();
            for request in rx {
                let mut report = match request {
                    Request::Verify(id) => {
                        let json = session.verify(id).to_string();
                        handle.invoke_mut(move |tools| tools.verified(id, json));
                        continue;
                    }
                    Request::Restore => json!({"kind":"restore"}),
                    request => session.select(request),
                };
                #[cfg(wheel_wayland)]
                if layer
                    && report["kind"] != "restore"
                    && let Some(cursor) = linux::cursor()
                {
                    report["cursor"] = cursor;
                }
                let json = report.to_string();
                handle.invoke_mut(move |tools| tools.selection_ready(json));
            }
        });
        #[cfg(target_os = "linux")]
        linux::listen(tx.clone());
        #[cfg(windows)]
        win::listen(tx.clone());
        self.requests = Some(tx);
    }

    #[qslot]
    fn select_urls(&mut self, json: String) {
        self.start();
        if json.len() > MAX_BYTES {
            self.selection_ready(failure(TOO_LARGE).to_string());
        } else if self
            .requests
            .as_ref()
            .unwrap()
            .try_send(Request::Drop(json))
            .is_err()
        {
            self.selection_ready(failure("Selection queue is busy").to_string());
        }
    }
}

#[cfg(target_os = "linux")]
pub use linux::forward_or_prepare;
#[cfg(windows)]
pub use win::forward_or_prepare;

#[cfg(windows)]
mod win {
    use super::Request;
    use std::sync::{OnceLock, mpsc};

    static SENDER: OnceLock<mpsc::SyncSender<Request>> = OnceLock::new();

    unsafe extern "C" {
        fn wheel_win_forward(restore: bool) -> bool;
        fn wheel_win_listen();
        fn wheel_win_place(title: *const u16);
    }

    pub fn forward_or_prepare() -> bool {
        let restore = std::env::args_os().nth(1).is_none_or(|a| a != "--tray");
        // SAFETY: only queries and posts to windows; takes no pointers.
        unsafe { wheel_win_forward(restore) }
    }

    pub(super) fn listen(tx: mpsc::SyncSender<Request>) {
        if SENDER.set(tx).is_ok() {
            // SAFETY: starts one detached message loop, after SENDER is ready.
            unsafe { wheel_win_listen() }
        }
    }

    pub(super) fn place(title: &str) {
        let title: Vec<u16> = title.encode_utf16().chain([0]).collect();
        // SAFETY: NUL-terminated and alive for the call.
        unsafe { wheel_win_place(title.as_ptr()) }
    }

    #[unsafe(no_mangle)]
    extern "C" fn wheel_win_event(restore: bool, data: *const u8, len: usize) {
        let request = if restore {
            Request::Restore
        } else {
            // SAFETY: the C++ caller passes a live std::string buffer of `len` bytes.
            Request::Explorer(unsafe { std::slice::from_raw_parts(data, len) }.to_vec())
        };
        if let Some(tx) = SENDER.get() {
            let _ = tx.try_send(request);
        }
    }
}

#[cfg(target_os = "linux")]
mod linux {
    use super::*;
    use std::{
        ffi::{OsStr, OsString},
        fs::File,
        os::unix::{
            ffi::OsStrExt,
            fs::{FileTypeExt, MetadataExt, OpenOptionsExt},
            net::UnixDatagram,
        },
        sync::Mutex,
        time::Duration,
    };

    // Wayland does not expose global pointer coordinates. Hyprland can supply
    // both the cursor and monitor geometry in one read-only IPC request.
    #[cfg(wheel_wayland)]
    pub(super) fn cursor() -> Option<Value> {
        use std::io::{Read, Write};
        use std::os::unix::net::UnixStream;
        let signature = std::env::var("HYPRLAND_INSTANCE_SIGNATURE").ok()?;
        if signature.is_empty() || signature.contains('/') {
            return None;
        }
        let runtime = std::env::var_os("XDG_RUNTIME_DIR")?;
        let path = Path::new(&runtime)
            .join("hypr")
            .join(signature)
            .join(".socket.sock");
        let mut socket = UnixStream::connect(path).ok()?;
        socket
            .set_read_timeout(Some(Duration::from_millis(100)))
            .ok()?;
        socket.write_all(b"[[BATCH]]j/cursorpos;j/monitors").ok()?;
        let mut bytes = Vec::new();
        socket.take(MAX_BYTES as u64).read_to_end(&mut bytes).ok()?;
        cursor_geometry(&bytes)
    }

    #[cfg(any(wheel_wayland, test))]
    fn cursor_geometry(bytes: &[u8]) -> Option<Value> {
        let mut replies = serde_json::Deserializer::from_slice(bytes).into_iter::<Value>();
        let point = replies.next()?.ok()?;
        let monitors = replies.next()?.ok()?;
        for m in monitors.as_array()? {
            let x = point["x"].as_f64()? - m["x"].as_f64()?;
            let y = point["y"].as_f64()? - m["y"].as_f64()?;
            let scale = m["scale"].as_f64()?;
            if scale <= 0.0 {
                continue;
            }
            let mut w = m["width"].as_f64()? / scale;
            let mut h = m["height"].as_f64()? / scale;
            if m["transform"].as_u64()? % 2 == 1 {
                std::mem::swap(&mut w, &mut h);
            }
            if x >= 0.0 && y >= 0.0 && x < w && y < h {
                return Some(json!({"x":x,"y":y,"width":w,"height":h}));
            }
        }
        None
    }

    // Selection packets always contain absolute paths or are empty.
    const RESTORE: &[u8] = b"restore";

    struct Listener {
        socket: UnixDatagram,
        _lock: File,
    }

    static STARTUP: Mutex<(Option<Listener>, Option<Request>)> = Mutex::new((None, None));

    // NUL-terminated absolute Linux paths preserve non-UTF-8 names and the caller's cwd.
    fn encode(args: impl Iterator<Item = OsString>) -> io::Result<Vec<u8>> {
        let mut bytes = Vec::new();
        for (index, arg) in args.enumerate() {
            let path = std::path::absolute(arg)?;
            if index >= MAX_ITEMS || bytes.len() + path.as_os_str().len() + 1 > MAX_BYTES {
                return Err(io::Error::other(TOO_LARGE));
            }
            bytes.extend_from_slice(path.as_os_str().as_bytes());
            bytes.push(0);
        }
        Ok(bytes)
    }

    pub(super) fn decode(bytes: &[u8]) -> io::Result<Vec<PathBuf>> {
        if bytes.len() > MAX_BYTES {
            return Err(io::Error::other(TOO_LARGE));
        }
        let mut paths = Vec::new();
        for part in bytes.split_inclusive(|b| *b == 0) {
            if paths.len() >= MAX_ITEMS || !part.starts_with(b"/") || !part.ends_with(&[0]) {
                return Err(io::Error::other("Invalid wheel selection"));
            }
            paths.push(PathBuf::from(OsStr::from_bytes(&part[..part.len() - 1])));
        }
        Ok(paths)
    }

    fn route(dir: &Path, request: Option<&[u8]>) -> io::Result<Option<Listener>> {
        let uid = rustix::process::geteuid().as_raw();
        let meta = dir.symlink_metadata()?;
        if !dir.is_absolute() || !meta.is_dir() || meta.uid() != uid || meta.mode() & 0o077 != 0 {
            return Err(io::Error::other(
                "Expected a private, user-owned XDG_RUNTIME_DIR",
            ));
        }
        let path = dir.join("fartools-wheel.sock");
        let lock = File::options()
            .create(true)
            .write(true)
            .truncate(false)
            .mode(0o600)
            .open(dir.join("fartools-wheel.lock"))?;
        // Only the lock owner can replace a stale endpoint. Allow a racing owner time to bind.
        for attempt in 0..=20 {
            match lock.try_lock() {
                Ok(()) => {
                    match path.symlink_metadata() {
                        Ok(m) if m.file_type().is_socket() && m.uid() == uid => {
                            fs::remove_file(&path)?
                        }
                        Ok(_) => return Err(io::Error::other("Unexpected wheel socket entry")),
                        Err(e) if e.kind() == io::ErrorKind::NotFound => (),
                        Err(e) => return Err(e),
                    }
                    return Ok(Some(Listener {
                        socket: UnixDatagram::bind(path)?,
                        _lock: lock,
                    }));
                }
                Err(fs::TryLockError::Error(e)) => return Err(e),
                Err(fs::TryLockError::WouldBlock) => (),
            }
            let Some(bytes) = request else {
                return Ok(None);
            };
            let client = UnixDatagram::unbound()?;
            client.set_write_timeout(Some(Duration::from_millis(500)))?;
            match client.send_to(bytes, &path) {
                Ok(_) => return Ok(None),
                Err(e)
                    if attempt < 20
                        && matches!(
                            e.kind(),
                            io::ErrorKind::NotFound | io::ErrorKind::ConnectionRefused
                        ) =>
                {
                    thread::sleep(Duration::from_millis(10))
                }
                Err(e) => return Err(e),
            }
        }
        unreachable!()
    }

    pub fn forward_or_prepare() -> bool {
        let mut args = std::env::args_os().skip(1);
        let wheel = args.next().is_some_and(|a| a == "--wheel");
        let request = wheel.then(|| encode(args)).transpose().unwrap_or_else(|e| {
            eprintln!("--wheel: {e}");
            std::process::exit(2);
        });
        let endpoint = std::env::var_os("XDG_RUNTIME_DIR")
            .ok_or_else(|| io::Error::other("XDG_RUNTIME_DIR is unset"))
            .and_then(|dir| route(Path::new(&dir), Some(request.as_deref().unwrap_or(RESTORE))));
        let listener = match endpoint {
            Ok(None) => return true,
            Ok(listener) => listener,
            Err(e)
                if wheel
                    && matches!(
                        e.kind(),
                        io::ErrorKind::WouldBlock | io::ErrorKind::TimedOut
                    ) =>
            {
                eprintln!("--wheel: selection queue is busy");
                std::process::exit(1);
            }
            Err(e) => {
                eprintln!("Wheel IPC unavailable: {e}");
                None
            }
        };
        *STARTUP.lock().unwrap() = (listener, request.map(Request::Wheel));
        false
    }

    pub(super) fn listen(tx: mpsc::SyncSender<Request>) {
        let (listener, initial) = std::mem::take(&mut *STARTUP.lock().unwrap());
        if let Some(request) = initial {
            let _ = tx.try_send(request);
        }
        let Some(listener) = listener else { return };
        thread::spawn(move || {
            // Keep the ownership lock until the receive loop exits.
            let _lock = listener._lock;
            let mut buffer = vec![0; MAX_BYTES + 1];
            while let Ok(n) = listener.socket.recv(&mut buffer) {
                let request = if &buffer[..n] == RESTORE {
                    Request::Restore
                } else {
                    Request::Wheel(buffer[..n].to_vec())
                };
                if tx.send(request).is_err() {
                    break;
                }
            }
        });
    }

    #[cfg(test)]
    mod tests {
        use super::*;
        use std::os::unix::fs::PermissionsExt;

        #[test]
        fn forwards_and_recovers_stale_socket_only_in_private_directory() {
            let dir = tempfile::tempdir().unwrap();
            let root = dir.path();
            fs::set_permissions(root, fs::Permissions::from_mode(0o755)).unwrap();
            assert!(route(root, None).is_err());
            fs::set_permissions(root, fs::Permissions::from_mode(0o700)).unwrap();
            let owner = route(root, None).unwrap().unwrap();
            let packet = encode([OsString::from("relative name")].into_iter()).unwrap();
            assert!(route(root, Some(&packet)).unwrap().is_none());
            let mut buf = [0; MAX_BYTES];
            owner
                .socket
                .set_read_timeout(Some(Duration::from_secs(1)))
                .unwrap();
            let n = owner.socket.recv(&mut buf).unwrap();
            assert_eq!(
                decode(&buf[..n]).unwrap(),
                [std::env::current_dir().unwrap().join("relative name")]
            );
            drop(owner);
            assert!(route(root, None).unwrap().is_some());
        }

        #[test]
        fn maps_pointer_to_rotated_scaled_output() {
            let reply = br#"{"x":-100,"y":300} [{"x":-720,"y":100,"width":1920,"height":1080,"scale":1.5,"transform":1}]"#;
            assert_eq!(
                cursor_geometry(reply),
                Some(json!({"x":620.0,"y":200.0,"width":720.0,"height":1280.0}))
            );
            assert_eq!(cursor_geometry(b"{} []"), None);
        }

        #[test]
        fn rejects_invalid_packets() {
            assert!(decode(b"relative\0").is_err());
            assert!(decode(b"/truncated").is_err());
            assert!(decode(&b"/\0".repeat(MAX_ITEMS + 1)).is_err());
            assert!(decode(&vec![0; MAX_BYTES + 1]).is_err());
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn classifies_local_urls() {
        let dir = tempfile::tempdir().unwrap();
        let url = |name: &str| {
            let path = dir.path().join(name);
            fs::write(&path, []).unwrap();
            url::Url::from_file_path(path).unwrap().to_string()
        };
        let folder = url::Url::from_file_path(dir.path()).unwrap().to_string();
        let a = url("a #.JPEG");
        let b = url("b.JpG");
        let report = |urls: Value| {
            Request::Drop(urls.to_string())
                .snapshot()
                .map(|s| s.report)
                .unwrap_or_else(|e| failure(&e.to_string()))
        };
        assert_eq!(
            report(json!([a, b])),
            json!({"kind":"files","count":2,"ext":"jpg","urls":[a, b],"folder":folder})
        );
        assert_eq!(report(json!([a, url("other.png"), b]))["ext"], "");
        assert_eq!(report(json!([url("README"), a]))["ext"], "");
        assert_eq!(report(json!([folder]))["kind"], "folders");
        let mixed = report(json!([a, folder]));
        assert_eq!(
            (&mixed["kind"], &mixed["ext"]),
            (&json!("mixed"), &json!(""))
        );
        assert_eq!(mixed["urls"], json!([a, folder]));
        assert_eq!(report(json!([]))["kind"], "empty");
        drop(dir);
        assert_eq!(report(json!([a]))["kind"], "error");
    }

    #[test]
    fn wheel_snapshot_is_current_unchanged_and_single_use() {
        let dir = tempfile::tempdir().unwrap();
        let file = dir.path().join("sample.png");
        fs::write(&file, b"original").unwrap();
        let request = || Request::Drop(json!([file_url(&file).unwrap()]).to_string());
        let mut session = Session::default();
        session.select(request());
        session.select(request());
        assert_eq!(session.verify(1)["kind"], "error");
        assert_eq!(session.verify(2)["expect"][0]["size"], 8);
        assert_eq!(session.verify(2)["kind"], "error");
        session.select(request());
        fs::write(&file, b"changed").unwrap();
        assert_eq!(session.verify(3)["kind"], "error");
        session.select(request());
        fs::remove_file(file).unwrap();
        assert_eq!(session.verify(4)["kind"], "error");
    }

    #[test]
    fn decodes_explorer_selection() {
        assert_eq!(
            explorer_paths(b"C:\\a b\0D:\\c\0").unwrap(),
            [PathBuf::from("C:\\a b"), PathBuf::from("D:\\c")]
        );
        assert!(explorer_paths(b"").unwrap().is_empty());
        assert!(explorer_paths(b"?").is_err());
        assert!(explorer_paths(&b"a\0".repeat(MAX_ITEMS + 1)).is_err());
    }

    #[test]
    fn rejects_invalid_drops() {
        for input in [
            "not json",
            r#"["https://example.org"]"#,
            r#"["file://remote/tmp"]"#,
        ] {
            assert!(dropped(input).is_err());
        }
        assert!(dropped(&" ".repeat(MAX_BYTES + 1)).is_err());
        assert!(dropped(&json!(vec!["file:///"; MAX_ITEMS + 1]).to_string()).is_err());
    }
}
