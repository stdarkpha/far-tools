"""Run with `mise exec -- python3 -B tests/lumen.py`. No desktop changes."""

import os
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import lumen

source = "import QtQuick\n" + lumen.ANCHOR + "\n    }\n"
binary = Path("/path with spaces/fartools")
installed = lumen.updated(source, binary)
assert lumen.updated(installed, binary) == installed
assert lumen.updated(installed, binary, remove=True) == source

# Exercise the real Shortcut with a fake active tab and detached-process sink.
shortcut = installed.split(lumen.BEGIN)[1].split(lumen.END)[0]
qml = """import QtQuick
import QtTest
Item {
    id: win
    property bool choosing: false
    property var tab: ({path: "/active folder", selectedItems: () => paths.map(path => ({path}))})
    property var paths: []
    property var calls: []
    function say(message) {}
    function execDetached(args) { calls.push(args); }
    SHORTCUT
    TestCase {
        name: "Lumen"
        when: windowShown
        function trigger() { keyClick(Qt.Key_QuoteLeft, Qt.AltModifier); }
        function test_selection() {
            trigger();
            compare(win.calls.length, 1);
            compare(win.calls.pop().slice(3), ["--wheel", "/active folder"]);
            win.tab.path = "recent://";
            trigger();
            win.tab.path = "/active folder";
            win.paths = ["/good", ""];
            trigger();
            win.paths = ["/one folder"];
            win.choosing = true;
            trigger();
            win.choosing = false;
            keyClick(Qt.Key_QuoteLeft);
            compare(win.calls.length, 0);
            for (const paths of [["/one folder"], ["/one", "/two"], ["/one file.jpg"], ["/a.jpg", "/b's `file`.jpg"]]) {
                win.paths = paths;
                trigger();
                compare(win.calls.length, 1);
                const argv = win.calls.pop();
                compare(argv.slice(2), ["/path with spaces/fartools", "--wheel"].concat(paths));
            }
        }
    }
}
""".replace("SHORTCUT", shortcut.replace("Quickshell.execDetached", "win.execDetached"))
with tempfile.TemporaryDirectory() as directory:
    test = Path(directory) / "tst_lumen.qml"
    test.write_text(qml)
    subprocess.run(
        ["qmltestrunner", "-input", test],
        check=True,
        env=dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software"),
    )
