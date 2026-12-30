fn main() {
    println!("cargo:rustc-check-cfg=cfg(wheel_wayland)");
    println!("cargo:rerun-if-changed=src/wheel.cpp");
    let os = std::env::var("CARGO_CFG_TARGET_OS").unwrap_or_default();
    if os == "windows" {
        println!("cargo:rerun-if-changed=scripts/fartools.rc");
        println!("cargo:rerun-if-changed=scripts/fartools.ico");
        let resource =
            std::path::PathBuf::from(std::env::var_os("OUT_DIR").unwrap()).join("fartools.res");
        let compiler = if cfg!(windows) { "rc.exe" } else { "llvm-rc" };
        let status = std::process::Command::new(compiler)
            .current_dir("scripts")
            .arg("/fo")
            .arg(&resource)
            .arg("fartools.rc")
            .status()
            .expect("Windows resource compiler required");
        assert!(status.success(), "Could not compile FarTools icon");
        println!("cargo:rustc-link-arg-bins={}", resource.display());

        println!("cargo:rerun-if-changed=src/wheel_win.cpp");
        cc::Build::new()
            .cpp(true)
            .std("c++17")
            .flag_if_supported("/EHsc")
            .file("src/wheel_win.cpp")
            .compile("wheel_win");
        for lib in ["user32", "ole32", "shell32", "uuid"] {
            println!("cargo:rustc-link-lib={lib}");
        }
        return;
    }
    if os != "linux" {
        return;
    }
    let mut build = cc::Build::new();
    for package in ["Qt6WaylandClient", "Qt6Quick", "wayland-client"] {
        let Ok(lib) = pkg_config::probe_library(package) else {
            println!("cargo:warning={package} unavailable; building frameless wheel only");
            return;
        };
        build.includes(lib.include_paths);
    }
    if let Ok(lib) = pkg_config::probe_library("KF6WindowSystem") {
        build.includes(lib.include_paths).define("WHEEL_BLUR", None);
    }
    build
        .cpp(true)
        .std("c++17")
        .file("src/wheel.cpp")
        .compile("wheel");
    println!("cargo:rustc-cfg=wheel_wayland");
}
