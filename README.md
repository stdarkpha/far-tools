<p align="center">
  <img src="docs/banner.png" width="100%" alt="FarTools. Many file tools, one shortcut: Neat, Sync, Hunt, Alter, Space, Dice and Swap. Runs on Windows and Linux.">
</p>

# FarTools

**Organize a download folder, compare two drives, or find the photos taking up the most space.** FarTools brings many local file tools and a live system dashboard into one desktop app, built with Rust and Qt Quick.

[Tools](#tools) · [Quick wheel](#quick-wheel) · [Themes](#dashboard-and-themes) · [Install](#install) · [File manager integration](#file-manager-integration) · [Troubleshooting](#troubleshooting)

> **Development status:** Linux has the most complete desktop integration. Windows opens the quick wheel from Explorer through a global shortcut. There is no macOS Finder adapter yet.

## Tools

Each tool works on local files. The pictures are frames from the product video, using demo files.

| [Neat](#neat-file-organizer) | [Sync](#sync-folder-synchronizer) | [Hunt](#hunt-duplicate-finder) | [Alter](#alter-bulk-rename) | [Space](#space-disk-analyzer) | [Dice](#dice-random-picker) | [Swap](#swap-file-converter) |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Organize | Synchronize | Find duplicates | Rename | Analyze | Pick | Convert |

### Neat: file organizer

<img src="docs/screens/neat.jpg" width="100%" alt="A Downloads folder after Neat moved 64 files into one folder per extension">

Sort a messy folder by category, by extension, or both.

1. Choose a folder and scan it.
2. Select the files, then **Process** by category presets or by file extensions.
3. Choose **Copy** or **Move** and a destination. Existing files are skipped, never overwritten.

Extension folders are named like `.pdf` and `.jpg`. Most file managers hide names that start with a dot, so turn on **Show hidden files** to see them.

### Sync: folder synchronizer

<img src="docs/screens/sync.jpg" width="100%" alt="Two linked folders both receiving the same photo after one move in Sync">

Keep folders or drives in step.

- **Compare:** start with a quick size and count check, compare file contents, review the differences, then choose which copies to update.
- **Virtual Bind:** open linked folders as one view. Creating a folder or moving a file there happens in every linked location.

### Hunt: duplicate finder

<img src="docs/screens/hunt.jpg" width="100%" alt="Hunt matching a photo with its resized copy">

Find byte-for-byte duplicates, or photos that only look the same, such as resized or re-encoded copies. Adjust the similarity and aspect-ratio tolerances, then quarantine or delete selected copies while keeping one in each group.

### Alter: bulk rename

<img src="docs/screens/alter.jpg" width="100%" alt="Alter previewing new file names while a replace rule is typed">

Combine naming rules (replace, case, add, remove, date and number) and check every new name before anything changes. Rename, move or copy the batch. You can undo the last rename or move in the current session. Undo does not cover copies.

### Space: disk analyzer

<img src="docs/screens/space.jpg" width="100%" alt="Space with the Footage folder opened as a cluster of its files">

See which files and folders fill a drive. Click a bubble in **Cluster** view to open it, or switch to **Treemap**, **Breakdown** or **Split** view.

### Dice: random picker

<img src="docs/screens/dice.jpg" width="100%" alt="Dice landing on a random image from a folder">

Pick a random file from one or more folders. Narrow the pool by extension, revisit recent picks, and turn on **Auto-open** to have the pick open in your default app.

### Swap: file converter

<img src="docs/screens/swap.jpg" width="100%" alt="Swap's format wheel open over a dragged JPG file">

Drag a file in and the wheel shows the formats it can become. Drop it on one. The new file is saved beside the original, which stays untouched. See [converters and their requirements](#swap-converters).

### A first workflow: clean up a photo archive

1. Open **Space** and scan the archive to identify the largest folders.
2. In **Hunt**, check for exact duplicates first. Run a separate visual search for resized or edited copies. Review the groups and quarantine uncertain matches rather than deleting them.
3. Use **Alter** to preview a consistent naming scheme, then **Neat** to copy the organized files into a new folder.
4. In **Sync**, compare the new folder with a backup. Choose a full comparison before applying changes; equal sizes alone do not guarantee identical contents.

> **Before a large job:** Try the workflow on a small copy first. Sync and Hunt apply changes one item at a time. Cancelling stops further work but does not roll back completed operations. Alter's undo does not cover copies.

## Quick wheel

<img src="docs/screens/wheel.jpg" width="100%" alt="The FarTools quick wheel showing the tools and Neat's two actions">

Press <kbd>Alt</kbd> + <kbd>&#96;</kbd> (backtick) to reach the tools without opening each page. It also opens from **Quick wheel** in the system tray.

- **With nothing selected** it shows all tools and accepts dropped files.
- **With a selection** it shows only the tools that fit. Neat grouping and Swap conversions run without opening the app. Neat first asks whether to copy or move the files; tick **Don't ask again** to remember the answer, and change it later in **Settings > Quick Wheel**. The other actions open the tool with your selection already loaded.

| Input | Result |
| --- | --- |
| Hover a sector | Reveal its actions |
| Click a sector | Pin the sector |
| Scroll or press the arrow keys | Rotate the selection |
| Press <kbd>Esc</kbd> or move focus away | Dismiss the wheel |

If a system tray is available, closing the window keeps FarTools running. Use **Show** to restore it or **Quit** to exit.

To send it files from a file manager, see [File manager integration](#file-manager-integration).

## Dashboard and themes

<img src="docs/screens/themes.jpg" width="100%" alt="The FarTools dashboard in different color themes">

The **Dashboard** shows live CPU, memory, disk and network activity with running processes and system information, so you can see what else is competing for resources during a large file job.

Use the built-in light or dark look, pick a theme preset, or on Linux follow your wallpaper colors with Matugen.

### Matugen theme sync

FarTools reads a **flat JSON palette**. You can have Matugen write one through a template, or use an existing Quickshell palette. FarTools does not need to launch Matugen itself.

The first existing file wins, in this order:

1. `~/.cache/quickshell/matugen.json`
2. `~/.cache/matugen/fartools.json`
3. `~/.cache/matugen/colors.json`
4. `~/.config/matugen/colors.json`

`XDG_CACHE_HOME` and `XDG_CONFIG_HOME` override the default directories. To try a palette, save the following as `~/.cache/matugen/fartools.json` **only if that path is unused** and no higher-priority file exists:

```json
{
  "surface": "#101A1E",
  "on_surface": "#E2EBEE",
  "primary": "#78DDF1",
  "on_primary": "#003640",
  "primary_container": "#174B55",
  "on_primary_container": "#B6F3FF"
}
```

Use snake_case keys with hex color strings, not nested `colors.dark` objects or CSS. `surface` determines whether the desktop palette is light or dark. The app checks for changes every second. Missing tokens use built-in defaults; without a palette, the app follows the OS color scheme. See [Theme.qml](src/qml/composables/Theme.qml) for the full token list.

## Swap converters

Swap calls local executables. Install only the tools you need and make sure they are on the `PATH` inherited by FarTools.

| Workflow | Required command |
| --- | --- |
| Raster images, icons, image → PDF | ImageMagick 7: `magick` |
| HEIC → JPG | `heif-convert` |
| SVG → PNG | `rsvg-convert` |
| Audio and video, including MP4 → GIF | `ffmpeg` |
| PDF → JPG or PNG, one image per page | Poppler: `pdftoppm` |
| DOCX → PDF | `libreoffice` (Windows: `soffice`) |
| CSV → JSON | `python3` (Windows: `python`) |

Outputs are created beside the source without replacing existing files. The directory must be writable and support hard links. Image-to-PDF also requires a local ImageMagick policy that permits PDF writing. [SWAP.md](SWAP.md) distinguishes implemented conversions from planned ones.

> **Before a large job:** Try the workflow on a small copy first. Sync and Hunt apply changes one item at a time. Cancelling stops further work but does not roll back completed operations.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| QtBridge cannot find Qt | Check `qmake -query QT_VERSION` in the same shell as Cargo. Confirm the Qt private headers match that version. |
| A QML module is missing | Run `qmake -query QT_INSTALL_QML` and check the named module in that Qt installation. |
| The wheel opens as a normal window | Check the Wayland build and runtime dependencies above. A frameless window is the expected fallback. |
| The Lumen shortcut stopped working | Verify the executable still exists, reapply the installer, then fully restart Lumen. |
| Wallpaper colors do not update | Check the first existing palette file, its modification time, and the flat `surface` token. |
| A conversion fails | Check the converter executable, output directory permissions, hard-link support, and any format-specific policy. |

## Development

The UI uses **Qt Quick Controls Material**. Rust handles scanning, file operations, and system data; [QtBridge](https://docs.rs/qtbridge/) exposes those services to QML. Debug builds hot-reload most QML edits. Restart after changing Rust or `src/qml/Main.qml`.

| Path | Purpose |
| --- | --- |
| [src/main.rs](src/main.rs) | Application entry point and bridge registration |
| [src/be/feature/](src/be/feature/) | Feature-specific Rust backends |
| [src/be/utils/](src/be/utils/) | Shared filesystem utilities |
| [src/qml/](src/qml/) | Pages, reusable controls, navigation, theme, and assets |
| [src/quick.rs](src/quick.rs) · [src/wheel.cpp](src/wheel.cpp) | Quick-wheel requests and native overlay support |
| [scripts/](scripts/) · [tests/](tests/) | Desktop integration scripts and focused tests |

### Run checks

```sh
cargo test --locked
node tests/rename.test.cjs
node tests/space.test.cjs
node tests/dice.test.cjs
node tests/wheel.test.cjs
python3 -B tests/lumen.py
```

The Lumen test uses an isolated configuration. It does not substitute for checking the shortcut in a running Lumen window.

## Install

### Download

Ready-made builds are on the [Releases](https://github.com/stdarkpha/far-tools/releases) page.

- **Linux:** download `FarTools-x86_64.AppImage`, then install it as the command used in the rest of this README. It needs glibc 2.35 or newer.

  ```sh
  install -Dm755 FarTools-x86_64.AppImage ~/.local/bin/fartools
  ```

  In the AppImage the quick wheel opens as a frameless window. For the Wayland overlay and blur, [build from source](#linux). The [converters](#swap-converters) are not bundled.

- **Windows:** run `FarTools-setup.exe`, or unpack `FarTools-windows-portable.zip`.

### Requirements

- A current stable **Rust** toolchain with Cargo and Rust 2024 edition support.
- **Qt 6.10 or newer**, including Qt Base and its private development headers, Qt Declarative, Quick Controls with Material, Quick Dialogs, Effects, Shapes, VectorImage, SVG support, and the Qt Labs Platform QML module. Keep headers, libraries, and QML modules on the same Qt version.
- A **C++17** compiler and Qt's **`qmake`** on `PATH`. For platform-specific Qt setup see the [QtBridge installation guide](https://docs.rs/crate/qtbridge/0.4.1).
- Optional: [mise](https://mise.jdx.dev/) for project tasks. Python 3 is needed for the Lumen installer. Node.js is used for JavaScript tests, not to run the desktop app.

### Linux

On Arch Linux or CachyOS:

```sh
sudo pacman -S --needed git base-devel pkgconf rustup qt6-base qt6-declarative qt6-svg
rustup default stable

git clone https://github.com/stdarkpha/far-tools.git
cd far-tools

export PATH="/usr/lib/qt6/bin:$PATH"
cargo build --release --locked
```

On other distributions, install the equivalent Qt development and QML packages. If Qt came from the Qt installer, put the `bin` directory of the desktop kit first on `PATH`. `qmake -query QT_VERSION` must report **6.10 or later**.

For the wheel as a Wayland overlay with blur, install [the optional packages](#wayland-overlay-and-blur) **before** building.

Then install it for your user, with an application menu entry. The rest of this README calls the program `~/.local/bin/fartools`. Run these from `far-tools`:

```sh
install -Dm755 target/release/fartools ~/.local/bin/fartools
install -Dm644 src/qml/assets/icon.png ~/.local/share/fartools/icon.png
mkdir -p ~/.local/share/applications
cat > ~/.local/share/applications/fartools.desktop <<EOF
[Desktop Entry]
Type=Application
Name=FarTools
Comment=Many file tools, one shortcut
Exec=$HOME/.local/bin/fartools
Icon=$HOME/.local/share/fartools/icon.png
Categories=Utility;FileTools;
EOF
```

The build still needs the Qt libraries and QML modules on the machine, so copying the program to another computer is not enough.

To update, run `git pull`, build again and repeat the first `install` line. To uninstall:

```sh
rm ~/.local/bin/fartools ~/.local/share/applications/fartools.desktop
rm -r ~/.local/share/fartools
```

<details>
<summary>Run without installing, or use mise</summary>

`cargo run --locked` starts a debug build. The included [mise.toml](mise.toml) adds the Arch Qt directory to `PATH` and provides these tasks:

```sh
mise run dev       # Debug build with QML hot reload
mise run build     # Release build
mise run lumen     # Optional: edits an existing Lumen installation
```

</details>

#### Wayland overlay and blur

The wheel falls back to a frameless window on X11 and unsupported Wayland setups. For the native overlay, install the optional dependencies **before building**:

```sh
# Arch Linux / CachyOS
sudo pacman -S --needed qt6-wayland wayland layer-shell-qt kwindowsystem
cargo build --release --locked
```

- **Build:** `pkg-config` must find `Qt6Quick`, `Qt6WaylandClient`, and `wayland-client`.
- **Runtime:** The compositor must support `zwlr_layer_shell_v1` version 4 or newer. LayerShellQt must provide the `org.kde.layershell` QML module.
- **Blur:** Optional `KF6WindowSystem` development files and compositor blur support enable blur inside the wheel sectors. Without them, sectors remain translucent.
- **Hyprland:** No window rules are required. Open the wheel and run `hyprctl layers`; look for `fartools-wheel`. The wheel appears near the pointer when coordinates are available, otherwise centered on the active output.

### Windows

Cross-build the installer from Linux with `sh scripts/windows.sh`; the script header lists what it needs. Run `target/FarTools-setup.exe` on a 64-bit Windows 10 or 11 PC. It installs for the current user, adds the Visual C++ runtime (Windows may ask for administrator approval) and a Start menu shortcut, and offers to start the app at login. Remove it from **Settings > Apps**. The installer is not code-signed, so SmartScreen may warn. `target/windows-dist` is the portable alternative.

## File manager integration

A file manager passes the selected files to FarTools like this, one path per argument:

```sh
~/.local/bin/fartools --wheel "/home/you/Photos" "/home/you/My file.jpg"
```

If FarTools is already running, the request goes to it. A request can hold up to 1,024 paths and 64 KiB of path data. A wheel shortcut cannot read the selection by itself: the file manager has to pass it.

In the files below, replace `/home/you` with your home directory. `~` is not expanded inside them.

### Windows Explorer

Built in. While FarTools runs, <kbd>Alt</kbd> + <kbd>&#96;</kbd> works system-wide. Over Explorer or the desktop it opens at the pointer with the selected items, or the current folder when nothing is selected. Nothing is loaded into `explorer.exe`.

### Lumen (LucidLumen / Quickshell)

The installer adds <kbd>Alt</kbd> + <kbd>&#96;</kbd> to Lumen's own windows. It edits a marked block in `~/.config/quickshell/lucidlumen/LumenWindow.qml` (respecting `XDG_CONFIG_HOME`), so back up local changes first. Run from `far-tools`:

```sh
python3 scripts/lumen.py --binary ~/.local/bin/fartools
```

1. Fully restart Lumen. Closing the last window can leave its process running.
2. Select local files or folders and press <kbd>Alt</kbd> + <kbd>&#96;</kbd>. With nothing selected, the current folder is used. Open and save dialogs are excluded.

Run the installer again after a Lumen update. To remove the shortcut, run `python3 scripts/lumen.py --remove` and restart Lumen.

### Dolphin (KDE)

Save as `~/.local/share/kio/servicemenus/fartools.desktop`:

```ini
[Desktop Entry]
Type=Service
MimeType=application/octet-stream;inode/directory;
Actions=fartools;

[Desktop Action fartools]
Name=FarTools quick wheel
Icon=/home/you/.local/share/fartools/icon.png
Exec=/home/you/.local/bin/fartools --wheel %F
```

Then allow it to run: `chmod +x ~/.local/share/kio/servicemenus/fartools.desktop`. Right-click a selection to find the entry.

### Nemo (Cinnamon)

Save as `~/.local/share/nemo/actions/fartools.nemo_action`:

```ini
[Nemo Action]
Name=FarTools quick wheel
Exec=/home/you/.local/bin/fartools --wheel %F
Selection=notnone
Extensions=any;
```

### Thunar (Xfce)

Open **Edit > Configure custom actions**, add an action and set:

- **Command:** `/home/you/.local/bin/fartools --wheel %F`
- **Appearance conditions:** file pattern `*`, with every file type and directories ticked.

### Nautilus (GNOME Files)

Save as `~/.local/share/nautilus/scripts/FarTools`:

```sh
#!/bin/sh
exec "$HOME/.local/bin/fartools" --wheel "$@"
```

Then `chmod +x ~/.local/share/nautilus/scripts/FarTools`. It appears under **Scripts** in the right-click menu.

For a shortcut, add this line to `~/.config/nautilus/scripts-accels` and run `nautilus -q`. GNOME already uses <kbd>Alt</kbd> + <kbd>&#96;</kbd> to switch windows, so this example adds <kbd>Ctrl</kbd>:

```
<Control><Alt>grave FarTools
```

### Yazi

Add to `~/.config/yazi/keymap.toml`:

```toml
[[mgr.prepend_keymap]]
on = "<A-`>"
run = "shell --orphan -- ~/.local/bin/fartools --wheel %s"
desc = "FarTools quick wheel"
```

Older Yazi releases use `"$@"` instead of `%s`.

### Any other file manager

If it can run a custom command on the selection, use `/home/you/.local/bin/fartools --wheel` followed by its placeholder for **all selected paths** (often `%F`). Do not wrap the placeholder in quotes, and do not join the paths into one string or go through the clipboard.

### Opening the wheel without a selection

Bind a desktop or compositor shortcut to `fartools --wheel`. For example, in `hyprland.conf`:

```
bind = ALT, grave, exec, ~/.local/bin/fartools --wheel
```

This opens the wheel with nothing selected. Do not bind the same keys as a file manager shortcut above, because the global one takes priority.

## Contributing

FarTools is open source and contributions are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) explains how to report a bug, set up the project and send a change.

## License

[MIT](LICENSE). The bundled icons keep their own licenses in [src/qml/assets/icons](src/qml/assets/icons/). Qt and QtBridge are separate projects under the LGPL or a commercial license, so check their terms before you distribute a compiled build.
