//! Desktop Matugen palette source. Stateless on purpose: QML compares `stamp()`
//! itself, so every Theme instance (incl. hot-reloaded copies) sees every change.
//! ponytail: JSON files only (no CSS fallback), polled via mtime; add `notify`
//! and a gtk colors.css parser when needed.

use crate::be::utils::files::local_path;
use qtbridge::qobject;
use std::{
    io::{Read, Write},
    path::PathBuf,
};

const THEME_LIMIT: u64 = 64 * 1024;

#[derive(Default)]
pub struct Matugen {
    /// Frozen screens of a running eyedropper; the files vanish when dropped.
    shots: Vec<(String, tempfile::NamedTempFile, Vec<u8>)>,
}

fn candidates() -> Vec<PathBuf> {
    let Some(home) = std::env::var_os("HOME").map(PathBuf::from) else {
        return vec![];
    };
    let cache =
        std::env::var_os("XDG_CACHE_HOME").map_or_else(|| home.join(".cache"), PathBuf::from);
    let config =
        std::env::var_os("XDG_CONFIG_HOME").map_or_else(|| home.join(".config"), PathBuf::from);
    vec![
        cache.join("quickshell/matugen.json"),
        cache.join("matugen/fartools.json"),
        cache.join("matugen/colors.json"),
        config.join("matugen/colors.json"),
    ]
}

fn source() -> Option<PathBuf> {
    candidates().into_iter().find(|p| p.is_file())
}

// Hyprland: per-window `no_blur` over hyprctl. "unset" hands it back to the config.
// ponytail: `pid:` hits our first window only (the wheel is a layer surface there);
// other compositors have no client-side off switch.
// Threaded so hyprctl never stalls the UI; the lock plus WANTED make the last call win.
#[cfg(target_os = "linux")]
fn set_blur(kind: i32, _: bool, _: bool) {
    use std::sync::{
        Mutex,
        atomic::{AtomicI32, Ordering},
    };
    static WANTED: AtomicI32 = AtomicI32::new(1);
    static LOCK: Mutex<()> = Mutex::new(());
    WANTED.store(kind, Ordering::SeqCst);
    std::thread::spawn(|| {
        let _guard = LOCK.lock();
        hypr_blur(WANTED.load(Ordering::SeqCst));
    });
}

#[cfg(target_os = "linux")]
fn hypr_blur(kind: i32) {
    let pid = std::process::id();
    // No match makes Hyprland fall back to the focused window: someone else's.
    let mapped = std::process::Command::new("hyprctl")
        .args(["clients", "-j"])
        .output()
        .is_ok_and(|o| String::from_utf8_lossy(&o.stdout).contains(&format!("\"pid\": {pid},")));
    if !mapped {
        return;
    }
    let value = if kind == 0 { "1" } else { "unset" };
    let window = format!("pid:{pid}");
    let dispatch = |args: &[&str]| {
        std::process::Command::new("hyprctl")
            .arg("dispatch")
            .args(args)
            .output()
            .is_ok_and(|o| o.stdout.starts_with(b"ok"))
    };
    let lua = format!(
        r#"hl.dsp.window.set_prop({{ window = "{window}", prop = "no_blur", value = "{value}" }})"#
    );
    // Lua config first, then the hyprlang dispatcher syntax.
    if !dispatch(&[&lua]) {
        dispatch(&["setprop", &window, "no_blur", value]);
    }
}

// DWMWA_SYSTEMBACKDROP_TYPE needs Windows 11 22H2.
#[cfg(windows)]
fn backdrop_available() -> bool {
    #[repr(C)]
    struct Version {
        size: u32,
        major: u32,
        minor: u32,
        build: u32,
        platform: u32,
        service_pack: [u16; 128],
    }
    // Unlike GetVersionEx, this one reports the real build without a manifest.
    #[link(name = "ntdll")]
    unsafe extern "system" {
        fn RtlGetVersion(version: *mut Version) -> i32;
    }
    let mut version = Version {
        size: size_of::<Version>() as u32,
        major: 0,
        minor: 0,
        build: 0,
        platform: 0,
        service_pack: [0; 128],
    };
    // SAFETY: `version` is live and carries its own size.
    unsafe { RtlGetVersion(&mut version) == 0 && version.build >= 22621 }
}

/// Backdrop, plus the native styles Qt drops from a frameless window: without
/// them there is no Snap, shadow, rounded corner or minimize animation.
#[cfg(windows)]
fn set_blur(kind: i32, dark: bool, frameless: bool) {
    use std::ffi::c_void;
    type Hwnd = *mut c_void;
    #[link(name = "user32")]
    unsafe extern "system" {
        fn FindWindowExW(parent: Hwnd, after: Hwnd, class: *const u16, title: *const u16) -> Hwnd;
        fn GetWindowThreadProcessId(window: Hwnd, process: *mut u32) -> u32;
        fn GetWindowTextW(window: Hwnd, text: *mut u16, max: i32) -> i32;
        fn GetWindowLongPtrW(window: Hwnd, index: i32) -> isize;
        fn SetWindowLongPtrW(window: Hwnd, index: i32, value: isize) -> isize;
        fn SetWindowPos(w: Hwnd, after: Hwnd, x: i32, y: i32, cx: i32, cy: i32, flags: u32) -> i32;
    }
    #[link(name = "dwmapi")]
    unsafe extern "system" {
        fn DwmSetWindowAttribute(window: Hwnd, attr: u32, value: *const c_void, size: u32) -> i32;
        fn DwmExtendFrameIntoClientArea(window: Hwnd, margins: *const [i32; 4]) -> i32;
    }
    // none, default (mica), acrylic, mica, mica alt
    let backdrop: i32 = [1, 2, 3, 2, 4].get(kind as usize).copied().unwrap_or(2);
    let margins = [if kind != 0 && backdrop_available() {
        -1
    } else {
        0
    }; 4];
    let dark = i32::from(dark);
    let null = std::ptr::null_mut();
    let mut window = null;
    loop {
        // SAFETY: walks top-level windows; all out-pointers are live locals.
        window = unsafe { FindWindowExW(null, window, std::ptr::null(), std::ptr::null()) };
        if window.is_null() {
            return;
        }
        let mut process = 0;
        let mut text = [0u16; 64];
        let len = unsafe {
            GetWindowThreadProcessId(window, &mut process);
            GetWindowTextW(window, text.as_mut_ptr(), text.len() as i32)
        };
        let title = String::from_utf16_lossy(&text[..len.max(0) as usize]);
        // The main window, not the quick wheel.
        if process == std::process::id()
            && (title == "FarTools" || title.starts_with("FarTools - "))
        {
            break;
        }
    }
    // SAFETY: `window` is ours; all values outlive the calls.
    unsafe {
        // WS_CAPTION | WS_THICKFRAME | WS_MINIMIZEBOX | WS_MAXIMIZEBOX. No WS_SYSMENU:
        // DWM would paint its own buttons behind ours.
        const FRAME: isize = 0x00C0_0000 | 0x0004_0000 | 0x0002_0000 | 0x0001_0000;
        let style = GetWindowLongPtrW(window, -16);
        if frameless && style & FRAME != FRAME {
            SetWindowLongPtrW(window, -16, style | FRAME);
        }
        // NOSIZE | NOMOVE | NOZORDER | NOACTIVATE | FRAMECHANGED. Qt measures the
        // frame before its own window flags change, so always measure again.
        SetWindowPos(window, null, 0, 0, 0, 0, 0x37);
        // Qt leaves frameless windows out of dark mode, which tints Mica.
        DwmSetWindowAttribute(window, 20, (&raw const dark).cast(), 4);
        DwmExtendFrameIntoClientArea(window, &margins);
        DwmSetWindowAttribute(window, 38, (&raw const backdrop).cast(), 4);
    }
}

#[cfg(not(any(target_os = "linux", windows)))]
fn set_blur(_: i32, _: bool, _: bool) {}

// ponytail: Windows and wlroots compositors (grim) only; GNOME, KDE and X11 would
// need the XDG portal or QScreen::grabWindow.
fn eyedropper_available() -> bool {
    cfg!(windows)
        || cfg!(target_os = "linux")
            && std::env::var_os("WAYLAND_DISPLAY").is_some()
            && std::env::var_os("PATH").is_some_and(|path| {
                std::env::split_paths(&path).any(|dir| dir.join("grim").is_file())
            })
}

/// One screen as a binary PPM.
#[cfg(target_os = "linux")]
fn grab(name: &str, _x: i32, _y: i32, _width: i32, _height: i32) -> Option<Vec<u8>> {
    let out = std::process::Command::new("grim")
        .args(["-o", name, "-t", "ppm", "-"])
        .output()
        .ok()?;
    out.status.success().then_some(out.stdout)
}

/// One screen, given in physical desktop pixels, as a binary PPM.
#[cfg(windows)]
fn grab(_name: &str, x: i32, y: i32, width: i32, height: i32) -> Option<Vec<u8>> {
    use std::{ffi::c_void, ptr::null_mut};
    type Handle = *mut c_void;
    #[repr(C)]
    struct Header {
        size: u32,
        width: i32,
        height: i32,
        planes: u16,
        bits: u16,
        rest: [u32; 6],
    }
    #[link(name = "user32")]
    unsafe extern "system" {
        fn GetDC(window: Handle) -> Handle;
        fn ReleaseDC(window: Handle, dc: Handle) -> i32;
    }
    #[link(name = "gdi32")]
    unsafe extern "system" {
        fn CreateCompatibleDC(dc: Handle) -> Handle;
        fn CreateDIBSection(
            dc: Handle,
            header: *const Header,
            usage: u32,
            bits: *mut *mut u8,
            section: Handle,
            offset: u32,
        ) -> Handle;
        fn SelectObject(dc: Handle, object: Handle) -> Handle;
        fn BitBlt(
            to: Handle,
            x: i32,
            y: i32,
            width: i32,
            height: i32,
            from: Handle,
            from_x: i32,
            from_y: i32,
            operation: u32,
        ) -> i32;
        fn DeleteObject(object: Handle) -> i32;
        fn DeleteDC(dc: Handle) -> i32;
    }
    const SRCCOPY_WITH_LAYERED: u32 = 0x00CC_0020 | 0x4000_0000;

    if !(1..=16384).contains(&width) || !(1..=16384).contains(&height) {
        return None;
    }
    let header = Header {
        size: size_of::<Header>() as u32,
        width,
        height: -height, // top-down rows
        planes: 1,
        bits: 32,
        rest: [0; 6],
    };
    // SAFETY: every handle is checked or harmless when null and freed once; `bits`
    // holds width * height BGRA pixels until the bitmap is deleted.
    unsafe {
        let screen = GetDC(null_mut());
        let memory = CreateCompatibleDC(screen);
        let mut bits = null_mut();
        let bitmap = CreateDIBSection(screen, &header, 0, &mut bits, null_mut(), 0);
        let mut ppm = None;
        if !bitmap.is_null() && !bits.is_null() {
            let previous = SelectObject(memory, bitmap);
            if BitBlt(
                memory,
                0,
                0,
                width,
                height,
                screen,
                x,
                y,
                SRCCOPY_WITH_LAYERED,
            ) != 0
            {
                let pixels = std::slice::from_raw_parts(bits, width as usize * height as usize * 4);
                ppm = Some(bgra_ppm(width, height, pixels));
            }
            SelectObject(memory, previous);
            DeleteObject(bitmap);
        }
        DeleteDC(memory);
        ReleaseDC(null_mut(), screen);
        ppm
    }
}

#[cfg(not(any(target_os = "linux", windows)))]
fn grab(_: &str, _: i32, _: i32, _: i32, _: i32) -> Option<Vec<u8>> {
    None
}

#[cfg(any(windows, test))]
fn bgra_ppm(width: i32, height: i32, pixels: &[u8]) -> Vec<u8> {
    let mut ppm = format!("P6\n{width} {height}\n255\n").into_bytes();
    for &[b, g, r, _] in pixels.as_chunks::<4>().0 {
        ppm.extend([r, g, b]);
    }
    ppm
}

/// Pixel of a binary PPM as "#rrggbb".
fn ppm_pixel(ppm: &[u8], x: i32, y: i32) -> Option<String> {
    let mut parts = ppm.splitn(4, |&b| b == b'\n');
    if parts.next()? != b"P6" {
        return None;
    }
    let (width, height) = std::str::from_utf8(parts.next()?).ok()?.split_once(' ')?;
    let (width, height): (usize, usize) = (width.parse().ok()?, height.parse().ok()?);
    let (x, y) = (usize::try_from(x).ok()?, usize::try_from(y).ok()?);
    if x >= width || y >= height {
        return None;
    }
    let at = (y * width + x) * 3;
    let [r, g, b] = *parts.nth(1)?.get(at..)?.first_chunk::<3>()?;
    Some(format!("#{r:02x}{g:02x}{b:02x}"))
}

#[qobject(Singleton, ConvertToCamelCase)]
impl Matugen {
    #[qslot]
    fn can_pick_color(&self) -> bool {
        eyedropper_available()
    }

    /// Freezes a screen for the eyedropper; returns its image URL, or "".
    #[qslot]
    fn grab_screen(&mut self, name: String, x: i32, y: i32, width: i32, height: i32) -> String {
        let mut shot = || {
            let ppm = grab(&name, x, y, width, height)?;
            let mut file = tempfile::Builder::new().suffix(".ppm").tempfile().ok()?;
            file.write_all(&ppm).ok()?;
            let url = url::Url::from_file_path(file.path()).ok()?.to_string();
            self.shots.push((url.clone(), file, ppm));
            Some(url)
        };
        shot().unwrap_or_default()
    }

    #[qslot]
    fn shot_color(&self, url: String, x: i32, y: i32) -> String {
        self.shots
            .iter()
            .find(|shot| shot.0 == url)
            .and_then(|shot| ppm_pixel(&shot.2, x, y))
            .unwrap_or_default()
    }

    #[qslot]
    fn drop_shots(&mut self) {
        self.shots.clear();
    }

    /// Changes whenever the active palette file or its mtime changes. "" if none.
    #[qslot]
    fn stamp(&self) -> String {
        let Some(path) = source() else {
            return String::new();
        };
        let nanos = path
            .metadata()
            .and_then(|m| m.modified())
            .ok()
            .and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok())
            .map_or(0, |d| d.as_nanos());
        format!("{}:{nanos}", path.display())
    }

    /// Raw file content ("" if none). QML parses it.
    #[qslot]
    fn read(&self) -> String {
        source()
            .and_then(|p| std::fs::read_to_string(p).ok())
            .unwrap_or_default()
    }

    /// Text of a user-picked theme file; "" if unreadable or too big. QML validates.
    #[qslot]
    fn read_theme(&self, location: String) -> String {
        let read = || {
            let path = local_path(&location)?;
            // Not a FIFO or device: opening or reading one would hang the UI.
            if !path.is_file() {
                return Err(std::io::Error::other("not a file"));
            }
            let mut text = String::new();
            std::fs::File::open(path)?
                .take(THEME_LIMIT + 1)
                .read_to_string(&mut text)?;
            Ok(text)
        };
        read()
            .ok()
            .filter(|t| t.len() as u64 <= THEME_LIMIT)
            .unwrap_or_default()
    }

    /// Saves an exported theme. Returns "" or why it failed.
    #[qslot]
    fn write_theme(&self, location: String, text: String) -> String {
        local_path(&location)
            .and_then(|path| std::fs::write(path, text))
            .err()
            .map_or_else(String::new, |e| e.to_string())
    }

    #[qslot]
    fn can_blur(&self) -> bool {
        #[cfg(windows)]
        return backdrop_available();
        #[cfg(not(windows))]
        return std::env::var_os("HYPRLAND_INSTANCE_SIGNATURE").is_some();
    }

    #[qslot]
    fn blur(&self, kind: i32, dark: bool, frameless: bool) {
        set_blur(kind, dark, frameless);
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn reads_ppm_pixels() {
        // 2x2 BGRA: red, green / blue, white.
        let ppm = super::bgra_ppm(
            2,
            2,
            &[0, 0, 255, 0, 0, 255, 0, 0, 255, 0, 0, 0, 255, 255, 255, 0],
        );
        let pixel = |x, y| super::ppm_pixel(&ppm, x, y);
        assert_eq!(pixel(1, 0).as_deref(), Some("#00ff00"));
        assert_eq!(pixel(0, 1).as_deref(), Some("#0000ff"));
        assert_eq!(pixel(2, 0), None);
        assert_eq!(pixel(-1, 0), None);
        assert_eq!(super::ppm_pixel(b"P6\n1 1\n255\n\x01", 0, 0), None);
        assert_eq!(super::ppm_pixel(b"", 0, 0), None);
    }
}
