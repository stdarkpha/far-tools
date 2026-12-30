#![cfg_attr(all(windows, not(debug_assertions)), windows_subsystem = "windows")]

mod be;
mod hot;
mod matugen;
mod quick;
mod settings;

use qtbridge::{QApp, include_bytes_qml, qobject};

#[derive(Default)]
pub struct Backend {}

// Features get ported here 1 by 1 as #[qslot]/#[qproperty] members.
#[qobject(Singleton)]
impl Backend {
    #[qslot]
    fn version(&self) -> String {
        env!("CARGO_PKG_VERSION").to_string()
    }
}

fn main() {
    #[cfg(any(target_os = "linux", windows))]
    if quick::forward_or_prepare() {
        return;
    }

    settings::adopt_old();

    // Both must be set before the engine exists.
    // SAFETY: single-threaded, nothing else reads env yet.
    #[cfg(not(windows))]
    unsafe {
        std::env::set_var("QT_QUICK_CONTROLS_STYLE", "Material");
    };
    // Qt reads the CRT environment, which `set_var` does not update on Windows.
    #[cfg(windows)]
    unsafe {
        unsafe extern "C" {
            fn _putenv_s(name: *const i8, value: *const i8) -> i32;
        }
        _putenv_s(c"QT_QUICK_CONTROLS_STYLE".as_ptr(), c"Material".as_ptr());
        // Drops the white GDI surface that shows through a translucent window.
        _putenv_s(
            c"QT_QPA_DISABLE_REDIRECTION_SURFACE".as_ptr(),
            c"1".as_ptr(),
        );
    };
    #[cfg(target_os = "linux")]
    unsafe {
        // Follow the OS light/dark setting via the XDG portal. Overrides e.g.
        // QT_QPA_PLATFORMTHEME=qt6ct, which has no colour-scheme support (and
        // silently does nothing when qt6ct isn't installed).
        std::env::set_var("QT_QPA_PLATFORMTHEME", "xdgdesktopportal");
    };

    include_bytes_qml!("qml");

    std::process::exit(
        QApp::new()
            .application_name("fartools")
            .register::<Backend>()
            .register::<quick::QuickTools>()
            .register::<be::utils::Places>()
            .register::<be::utils::cache::PageCache>()
            .register::<be::utils::files::FileTools>()
            .register::<be::feature::dashboard::DashboardTools>()
            .register::<be::feature::neat::Organizer>()
            .register::<be::feature::sync::SyncTools>()
            .register::<be::feature::hunt::HuntTools>()
            .register::<be::feature::explorer::ExplorerTools>()
            .register::<be::feature::alter::AlterTools>()
            .register::<be::feature::space::SpaceTools>()
            .register::<be::feature::swap::SwapTools>()
            .register::<hot::Dev>()
            .register::<matugen::Matugen>()
            .load_qml_from_file("qrc:/qml/Main.qml")
            .run(),
    );
}
