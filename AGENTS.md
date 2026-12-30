# FarTools — Qt Quick + Rust (qtbridge)

Run: `mise run dev` (debug, QML hot reload). Release: `mise run build`.

## Layout

```
src/main.rs            Rust entry; Backend singleton = bridge to Rust logic
src/hot.rs             debug-only QML hot reload (do not extend)
src/matugen.rs         desktop palette source
src/qml/
  Main.qml             window only; edits need restart (not hot-reloaded)
  App.qml              root of the UI, hot-swapped
  layouts/             shells (AppLayout)
  pages/               one file per feature, e.g. NeatPage.qml
  components/          reusable pieces, one component per file
  composables/         singleton state (Theme, Navigation); register in qmldir
  utils/               stateless helpers (Utils); register in qmldir
  assets/              icons/images, referenced as "../assets/..."
```

QML files must start with a capital letter. New singleton = `pragma Singleton`

- line in that folder's `qmldir`. New page = `pages/XPage.qml` + `page:
"XPage.qml"` on its entry in `Navigation.destinations`.

## UI rules (Material 3)

Pick in this order, stop at the first that works:

1. **Stock `QtQuick.Controls.Material` control** (`Button`, `Switch`, `TextField`,
   `ItemDelegate`, `Dialog`, `Menu`, `TabBar`, `ScrollBar`, `Page`, `ToolBar`,
   `Pane`, ...). Use `highlighted` / `flat` / `Material.roundedScale` for M3
   variants (filled = `highlighted`, text = `flat`).
2. **Stock control + override** only the piece that differs (`background`,
   `contentItem`, `Material.*`). Keep its states and ripple.
3. **Custom component** in `components/`, built from stock controls.
4. **Basic Item/Rectangle** last resort, with a comment saying why 1-3 failed.

Qt has no NavigationDrawer, Card, Chip or Top App Bar. Existing mappings:
drawer = `Pane` + `ListView` of `NavItem`; top bar = `Page.header` `ToolBar`;
surface/card = `Pane` with `Material.roundedScale`.

## Design system

- **Colours: only `Theme.*`** (composables/Theme.qml). Never hardcode hex or
  use `Material.Indigo`-style constants. Tokens come from the live Matugen
  palette, else `Palettes.builtin` (white cards on slate / OLED, accent from the open feature's
  logo SVG). Add missing tokens to both.
- Do not name a property `on<Capital>` (e.g. `onSurface`): QML reads it as a
  signal handler and silently yields black. Text-on-X tokens are `*Text`.
- Window is translucent with the desktop palette, solid with the built-in one: backgrounds use `Theme.window` / `Theme.panel`; keep
  `Material.background: "transparent"` on shell parts so blur shows through.
- Filled buttons: `Theme.primaryFill` with `Theme.primaryText` for label and icon
  (white in the built-in light palette).
- Keep `Theme.window` alpha below 1, or switching to the desktop palette loses blur.
- Text: `Label` with `font.pixelSize: Theme.type.*`; muted text uses
  `Theme.surfaceVariantText`, not `opacity`.
- Spacing multiples of 4; content surface margin 16, radius
  `Material.ExtraLargeScale`, elevation 0 (use colour, not shadow).
- State layers: hover 8%, via `Utils.alpha(Theme.surfaceText, 0.08)`.
  Always round hover, focus, selection and pressed layers, including dropdown
  items, table rows and tabs. Clip ripples to the same radius. Use the stock
  rounded control when possible; otherwise use `Global.RoundedState` (12 px)
  and prefer `Global.MenuItem` / `Global.ComboBox` for dropdowns.
- Hover tooltips: use `Global.HoverTip` instead of attached `ToolTip` styles.
  Keep 12 px corners, `Theme.type.labelMedium` plain text in `Theme.surfaceText`,
  and a solid `Theme.surfaceContainerHigh` background matching unselected
  Category Preset cards. Do not use backdrop blur.
- Scrollbars: use `Global.ScrollThumb` for both axes. Hide thumbs by default;
  fade them in when the pointer enters the scrollable container and out on
  exit (400 ms). Expand from 4 to 8 px on scrollbar hover. Keep the thumb
  visible in `Theme.primary` throughout a drag, even outside the container.
- Small buttons and icon-only actions: use `Global.ActionToolButton` or
  `Global.PressFeedback` for the same press, hold and elastic release as
  checkboxes. Keep hit areas fixed. Exclude sidebar and breadcrumb controls.
- Navigation rows: every button in a row must look the same. Icon-only actions
  beside a breadcrumb use `layout/NavButton` (32 px filled circle, 18 px
  icon), never a flat tool button. Fields and labelled buttons in that row are
  32 px high, matching those buttons, not the 40 px path bar. Size dense icon
  glyphs down so they look the same as their neighbours.
- Sliders: use `Global.Slider` (Space's Share bar look: gradient fill, pin knob, ticks
  for the rest; 32px hit area), not the stock `Slider`. Set `tint` for another accent.
- Toggles: use `Global.Switch` (24px track, 32px hit area), not the stock `Switch`.
- Checkboxes: scale the indicator down immediately on press (90 ms to 78%),
  hold it while pressed, then spring back on release or cancellation (400 ms,
  OutElastic). Include clickable row presses. Keep the hit area fixed and do
  not trigger tactile feedback from check-state changes alone.
- Accordions and other collapsible content: animate the container height and
  content opacity together on expand and collapse (400 ms). Clip overflow,
  keep content at its natural size, and hide it only after collapse finishes.
- Interactivity & transitions: after building any UI, always add smooth
  transitions for state changes (hover/press feedback, panel/drawer toggles,
  expand/collapse, page swaps, and toggle/click scale bounces) instead of
  instantaneous jumps.

## Rust bridge

- Rust logic lives in `#[qobject(Singleton)]` types registered in `main.rs`
  (`.register::<T>()`). QML calls `#[qslot]` methods / `qproperty!`.
- Keep UI state in QML composables; data/IO/long work in Rust. Heavy IO must
  not block the Qt thread: use `QThreadHandle` (see qtbridge docs).
- Rust changes need a restart; only `src/qml` hot reloads (except `Main.qml`).

## Page state and custom theme

- Feature pages keep their session in `<cache_dir>/fartools/pages/<key>.json`
  through `PageCache` (`src/be/utils/cache.rs`; add new keys to `KEYS`). Use
  `Global.PageState` with `capture` / `apply`; it shows the preloader. Call its
  `save()` first in the page's `Component.onDestruction`.
- Restored data may be stale; show no notice and block nothing. Every write
  sends what was listed, Rust verifies it right before writing, and on a
  mismatch writes nothing and replies `stale`: open `Global.StaleDialog`.
- Divider positions and panel open states go through `Global.LayoutMemory`
  (`layout.ini`), one unique `key` per split view or panel.
- Custom & Presets settings live in `Theme`'s store and apply only while its
  `mode` is `custom`. Imported themes go through `Palettes.parseTheme`.
- Corners follow the Custom roundness: `Theme.radius(n)` for surfaces,
  `Theme.pill(height)` for pills, and `Global.Button` / `Global.ActionToolButton`
  instead of the stock buttons (`node tests/roundness.test.cjs`).

## Shared filesystem utilities

Check `src/be/utils/` before writing new filesystem helpers. Keep reusable I/O
there, feature-specific work in `src/be/feature/<feature>/`, and document new
shared helpers here.

- `files::local_path(location)` converts a local `file:` URL to `PathBuf`.
  Pass URLs as identities between Rust and QML, never decoded labels or names.
- `files::scan_folders(&roots, deep)` scans local folder URLs on a worker.
  `false` reads the root only; `true` includes subdirectories. Returns valid
  folders, regular files (`url`, `name`, lowercase `ext`, `size` bytes, `mtime`
  Unix ms), skipped count and first error. Includes hidden files except the
  app database/sidecars; skips symlink entries and deduplicates overlapping roots.
  QML: `FileTools.scan(JSON.stringify(urls), deep)` -> `scanned(reportJson)`.
- `files::unchanged(&[Listed])` is false when a listed `{urls,size,mtime}`
  (`size: null` for folders) is missing or edited. Check it before writing.
- `files::reveal_file(location)` / `FileTools.reveal(url)` requests selection
  in the system file manager. Linux falls back to opening the parent folder.
  Listen for `FileTools.failed(message)` for reveal failures.
- `Places.refresh()` updates sidebar storage and shortcuts; `Places.scan(url)`
  lists child directories only. Use `FileTools` for file scans instead.
- `Neat.displayPath(url)` is for display only. `Organizer.process` is Neat's
  feature-specific copy/move bridge; it never replaces existing destinations.
- Sync: `SyncTools.inspect(JSON.stringify(urls), quick)` scans on a worker.
  Quick mode reports folder totals only; full mode compares relative paths and
  file contents. `progress` and `compared` carry JSON strings. The summary has
  `files`, `bytes`, `differences`, `missing`, `conflicts`, `examples` (up to 100
  differing paths), or `error`. Inspection never authorizes writes.
- `SyncTools.review(JSON.stringify(urls))` uses full comparison progress and
  adds all differing `entries: [{path, records, newest, missing}]`. Paths are
  relative UTF-8 strings. Records follow input order: `null` or `{url,size,mtime}`
  (bytes, Unix ms). `newest` is a zero-based index (first on ties); `missing`
  means at least one absent copy. Only a successful review caches a snapshot.
- `SyncTools.applyChanges(JSON.stringify({action,paths,source,target,missingOnly}))`
  consumes that snapshot. Pass exact reviewed paths, not URLs or records. For
  `sync`, source `-1` selects newest per path; `missingOnly` skips existing
  copies. `remove` deletes existing copies at the target, ignoring source and
  missingOnly. Target `-1` means all locations (excluding the sync source).
  `progress` JSON is `{done,total,bytes,totalBytes,path}` counting destination
  operations and bytes copied. `changed` JSON is `{}` or `{error}`. Rescan
  after completion or cancellation: files commit individually, without batch
  rollback. New jobs and `cancel()` invalidate reviews and suppress stale signals.
  Sync stages files beside the destination, preserves mtime and requires hard
  link support when publishing a missing copy without overwriting arrivals.
- Neat and Hunt share `layout/FolderPicker.qml` (navigation, choose, browse)
  and `global/ModeCard.qml`. Keep navigation state separate for each feature.
- `HuntTools.scan(JSON.stringify({folders,visual,quick,threshold,aspect}))`
  scans recursively. Regular mode verifies identical bytes; visual mode uses
  image difference hash distance (0–30) and aspect tolerance (0–50%), or exact
  image contents for Quick. `progress` and `finished` carry JSON strings.
- `HuntTools.apply(JSON.stringify({urls,action}))` consumes a successful scan
  snapshot. Confirm `quarantine` or `delete` first; retain one file per group.
  Rescan after `changed` (JSON with optional error and quarantine directory).
  Quarantine batches store `originals.json` under local app data. Operations
  commit individually; `cancel()` invalidates the snapshot without rollback.
- `AlterTools.scan(url, deep)` lists one folder on a worker; `scanned(folder, deep,
report)` echoes the request so stale results can be dropped.
  `apply(JSON.stringify({files: [{url,name,dirs}],target,copy}))` renames in
  place, or moves/copies into the `target` folder URL. It checks the whole batch
  first, never replaces files, and rolls back failed renames and moves (not
  copies). `revert()` undoes the last rename or move of this session.
  `finished` carries `{done}` or `{error}`; rescan afterwards.
- `utils/Rename.js` is the pure Alter rule engine and card schema. Add a rule
  field there, not in QML. Check: `node tests/rename.test.cjs`.
- Scanned files also carry `created` and `accessed` (Unix ms, 0 if unavailable).
- `SpaceTools.scan(url)` measures each immediate child of a folder on a worker,
  replacing any running scan. `scanned(folder, report)` carries
  `{items: [{url,name,ext,dir,size}],skipped,error}`, largest first. Sizes are
  allocated bytes on Unix; hard links count once and symlinks are not followed.
  `cancel()` stops without a signal. `progress(folder, done, total)` counts
  immediate children. The page scans only when Scan is pressed.
  The cluster view calls the same `scan` for a clicked folder's contents.
- `utils/Space.js` is the pure treemap and cluster layout. Check: `node tests/space.test.cjs`.
- `global/Stat.qml` is the icon, value and title cell for summary strips.
