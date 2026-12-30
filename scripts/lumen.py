"""Install or remove FarTools's window-local Lumen shortcut."""

import argparse
import json
import os
import stat
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
WINDOW = CONFIG / "quickshell/lucidlumen/LumenWindow.qml"
ANCHOR = '    Shortcut {\n        sequences: ["Ctrl+T"]'
BEGIN = "    // BEGIN FarTools quick wheel\n"
END = "    // END FarTools quick wheel\n\n"
SHORTCUT = r"""    Shortcut {
        sequence: "Alt+\u0060"
        context: Qt.WindowShortcut
        autoRepeat: false
        enabled: !win.choosing && !!win.tab
        onActivated: {
            const selected = win.tab.selectedItems();
            const paths = selected.length ? selected.map(item => item.path) : [win.tab.path];
            if (paths.some(path => !path || !path.startsWith("/"))) {
                win.say("FarTools needs local files or folders.");
                return;
            }
            Quickshell.execDetached(COMMAND.concat(paths));
        }
    }
"""


def updated(source, executable, remove=False):
    if BEGIN in source or END in source:
        if source.count(BEGIN) != 1 or source.count(END) != 1:
            raise SystemExit("Unexpected FarTools markers; leaving Lumen unchanged.")
        before, _, rest = source.partition(BEGIN)
        block, end, after = rest.partition(END)
        if not end or not block.startswith("    Shortcut {"):
            raise SystemExit("Invalid FarTools block; leaving Lumen unchanged.")
        source = before + after
    if remove:
        return source
    if source.count(ANCHOR) != 1 or '"Alt+\\u0060"' in source or '"Alt+`"' in source:
        raise SystemExit(
            "Unknown Lumen layout or conflicting shortcut; not installing."
        )
    command = [
        "/bin/sh",
        str(ROOT / "scripts/with-layer.sh"),
        str(executable),
        "--wheel",
    ]
    shortcut = SHORTCUT.replace("COMMAND", json.dumps(command))
    return source.replace(ANCHOR, BEGIN + shortcut + END + ANCHOR)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--remove", action="store_true")
    parser.add_argument(
        "--binary", type=Path, default=ROOT / "target/debug/fartools"
    )
    args = parser.parse_args()
    executable = args.binary.resolve()
    if not args.remove and not (
        executable.is_file() and os.access(executable, os.X_OK)
    ):
        raise SystemExit(f"Build FarTools first or specify --binary: {executable}")
    window = WINDOW.resolve(strict=True)
    original = window.read_bytes()
    result = updated(original.decode(), executable, args.remove).encode()
    if result == original:
        print("Lumen shortcut already in requested state.")
        return
    with tempfile.NamedTemporaryFile(dir=window.parent, delete=False) as tmp:
        path = Path(tmp.name)
    try:
        path.write_bytes(result)
        path.chmod(stat.S_IMODE(window.stat().st_mode))
        if window.read_bytes() != original:
            raise SystemExit("Lumen changed during installation; try again.")
        path.replace(window)
    finally:
        path.unlink(missing_ok=True)
    print(f"Updated {window}. Restart Lumen if it is already running.")


if __name__ == "__main__":
    main()
