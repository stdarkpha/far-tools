# FarTools quick wheel

## Phase 1 - tray and preview

- [x] Keep FarTools running when closed if a system tray is available. Offer Show, Quick wheel and Quit. Restore the running Linux instance on relaunch.
- [x] Open the wheel from the tray or with Alt + grave (backtick) while FarTools is focused. With no selection, preview all seven features and accept local drops.
- [x] Show feature logos, reveal actions on hover, click to pin, rotate with scrolling or arrow keys, and dismiss with Escape or loss of focus.
- [x] Classify local paths on a worker. Filter sectors by selection and reuse Swap's supported conversions. Scope mixed file/folder selections to the selected roots and report inaccessible paths.
- [x] Accept Linux `--wheel` requests in the running instance. Limit selections to 1,024 paths and 64 KiB of encoded data.

- [x] Use a native `fartools-wheel` overlay with click-through margins on compatible Wayland desktops. Position near the pointer on Hyprland and center on the active output when pointer coordinates are unavailable.

### Linux overlay requirements

Build with `pkg-config`, Qt 6 Quick, Qt 6 Wayland Client and Wayland client development files. At runtime use a compositor with `zwlr_layer_shell_v1` v4 or newer and a matching LayerShellQt with `org.kde.layershell` QML bindings. On Arch/CachyOS install `layer-shell-qt` with the system package manager. No Hyprland rules are required. X11, missing modules and unsupported compositors use the frameless tool window instead.

For per-wedge backdrop blur, build with `KF6WindowSystem` (`kwindowsystem` on Arch/CachyOS) and enable blur in the compositor. The wheel requests blur only inside its translucent wedges. Without that build dependency or compositor support, the wedges remain translucent without blur.

`mise run dev` also recognizes an extracted LayerShellQt package under `target/layer/usr/lib`. This local override is not distributed or retained by `cargo clean`; prefer the installed package for standalone builds. To check, open the wheel and look for `fartools-wheel` in `hyprctl layers` rather than `hyprctl clients`.

With a selection, Neat and Swap run directly from the wheel without restoring the main window. Other actions open feature workflows. Refresh leaves the virtual selection and lists the original folder.

From the repository root after a debug build:

```sh
target/debug/fartools --wheel
target/debug/fartools --wheel src tests
target/debug/fartools --wheel src/qml/assets/logo/neat.svg
```

## Phase 2 - file manager handoff

- [x] Lumen: install the Alt + grave (backtick) shortcut. With no selection, pass the active local directory as one folder. Test Qt shortcut handling and the launch command separately for all four selections, spaces, cold start and tray handoff.
- [ ] Confirm the shortcut manually in a live Lumen window.
- [ ] Support other Linux file managers through their selection APIs or extensions. A Wayland global shortcut alone cannot read the focused application's selection. Do not simulate copying or read the clipboard.
- [x] Windows Explorer: global Alt + grave (backtick) reads the active tab or desktop selection through Shell COM.
- [ ] Confirm the Explorer shortcut manually on real Windows.
- [ ] Later add an equivalent macOS Finder adapter.

### Lumen setup

Run from the repository root after building FarTools. The installer adds a marked shortcut block in `~/.config/quickshell/lucidlumen/LumenWindow.qml` (respects `XDG_CONFIG_HOME`). Reapply after a Lumen update or moving the project. Restart Lumen if already running; closing the last window can leave its process alive.

```sh
mise run lumen
mise run lumen -- --binary target/release/fartools  # optional alternative
mise run lumen -- --remove                              # uninstall
mise exec -- python3 -B tests/lumen.py                  # isolated shortcut test
```

Select local files or folders in the active Lumen tab and press Alt + backtick. The shortcut is scoped to file manager windows, not open/save dialogs. It sends the exact selection as separate path arguments to `--wheel`, without using the clipboard. Empty or non-local selections show a Lumen message. The shared launcher loads the same optional LayerShellQt runtime as `mise run dev`.

## Phase 3 - connect actions

- [x] Connect all seven feature pages, including Sync and Swap, to verified wheel requests.
- [x] Test expired, replayed, changed and missing selections in Rust.
- [x] Create disposable Windows VM fixtures with selected images, an unselected sibling and two folders.
- [x] Verify the rebuilt installer and wheel workflows in the Windows VM.
- [x] Remove VM fixtures after testing.

- [x] Keep a single-use selection snapshot in Rust per request (URLs, types, sizes and modification times). Reject stale actions and revalidate paths before execution.
- [x] Route actions to feature workflows. Keep review and confirmation for destructive changes. Test that unselected files remain untouched.

### Multiple folders

- [x] Neat: copy top-level files in each selected folder into category or extension subfolders directly.
- [x] Sync: compare folders, or open Explorer and bind selected folders directly without running Sync checks.
- [x] Hunt: find duplicate files or duplicate photos.
- [x] Dice: pick a random file across the selected folders.

### One folder

- [x] Offer the same Neat, Hunt and Dice actions, without Sync.
- [x] Alter: bulk rename the selected folder's contents.
- [x] Space: open the app and analyze the selected folder.

### Multiple files

**Only use explicitly selected files. Never scan parents or include siblings, even for files from different directories.**

- [x] Neat: copy only selected files into category or extension folders beside the originals.
- [x] Hunt: check the selection for duplicate files or photos.
- [x] Alter: bulk rename the selection.
- [x] Dice: pick one selected file.
- [x] Swap: convert the selection only when all files share a supported input format.
- [x] Space: analyze only selected items, including files in different directories.

### One file

- [x] Read the extension first, lowercasing and treating `.jpeg` as `.jpg`. Show only Swap output formats directly as sectors, without a submenu. Explain when no conversion is supported.
- [x] Convert only the selected file to the chosen output format.

## Direct wheel actions

- [x] Windows Swap: use the native PDF renderer instead of pdftoppm. Verified both JPG and PNG via Explorer on a two-page PDF without Poppler; page order, colors and dimensions matched.

- [x] Remove the Neat method picker and dispatch grouping on a worker, without overwrites.
- [x] Ask Copy or Move over the wheel before Neat groups a selection, with "Don't ask again" (reset in Settings > Quick Wheel).
- [x] Start single and batch Swap conversions without opening the app or a confirmation dialog.
- [x] Windows Explorer: category and extension each copied two selected PNGs, excluding the sibling. FarTools stayed minimized.
- [x] Windows Explorer: two PNGs to JPG and a single PNG to WebP, no confirmation or window restore. Verified the unselected PNG was unchanged and removed the temporary VM files.

## Windows 11 VM verification (earlier review-based build)

- [x] Local Windows executable matches the deployed executable (executable SHA-256 `1a282bd6ec54e54b54d0544c9d16361170b7e1f3c8eef3228fcf2aec1673571a`).
- [x] Explorer: single PNG to JPG and two PNGs to WebP after review. No output for the unselected sibling; original bytes match.
- [x] Two PNGs: Hunt exact and visual each scanned two files, Space measured 820 bytes, Dice showed two eligible files and picked one, Neat showed the method dialog and two files. Alter showed two selected files (PNG and TXT); Refresh restored seven root files.
- [x] Two folders: Sync opened a combined Explorer view, Compare reported two missing copies, Hunt found one group, Neat grouped both files by category and Dice picked from two. Removed only the temporary Right binding.
- [x] One folder: Alter and Space showed only first.png (410 bytes). The wheel excluded Sync.
- [x] Changed a PNG after opening the wheel: launch was rejected. Removed the VM test tree and verified it no longer existed.
- [x] Linux debug build, formatting, seven Node suites, Qt cache harness (14 passed) and Rust tests (59 passed, 1 ignored).

VM coverage used representative actions, not every converter or combination. Rename, move, delete and synchronization writes were not exercised through the VM wheel.
