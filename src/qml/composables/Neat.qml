pragma Singleton
import QtQuick
import QtCore
import fartools

QtObject {
    id: neat
    readonly property Settings settings: Settings {
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/FarTools/neat.ini"
        property string wheelMethod: "ask" // ask | copy | move
    }
    readonly property ListModel presets: ListModel {
        Component.onCompleted: {
            append({
                name: "Document",
                symbol: "file-text",
                tint: Theme.documentPreset.toString(),
                extensions: "pdf, doc, docx, xls, xlsx, ppt, pptx, txt, csv, ai, psd, pur"
            });
            append({
                name: "Audio",
                symbol: "music",
                tint: Theme.audioPreset.toString(),
                extensions: "mp3, wav, aac, flac, ogg, m4a"
            });
            append({
                name: "Picture",
                symbol: "image",
                tint: Theme.picturePreset.toString(),
                extensions: "jpg, jpeg, png, gif, bmp, tiff, webp"
            });
            append({
                name: "Video",
                symbol: "video",
                tint: Theme.videoPreset.toString(),
                extensions: "mp4, avi, mov, wmv, flv, mkv, webm"
            });
        }
    }

    function categoryNames() {
        const names = Object.create(null);
        for (let i = 0; i < presets.count; ++i) {
            const preset = presets.get(i);
            for (const ext of preset.extensions.toLowerCase().split(/,\s*/)) {
                if (ext && !(ext in names))
                    names[ext] = preset.name;
            }
        }
        return names;
    }

    readonly property url home: StandardPaths.writableLocation(StandardPaths.HomeLocation)
    property var history: [StandardPaths.writableLocation(StandardPaths.DesktopLocation).toString()]
    property int position: 0
    readonly property url location: history[position]
    readonly property bool canGoBack: position > 0
    readonly property bool canGoForward: position + 1 < history.length

    function navigate(destination: url) {
        if (destination === location)
            return;
        history = history.slice(0, position + 1).concat(destination.toString());
        position++;
    }

    function back() {
        if (canGoBack)
            position--;
    }
    function forward() {
        if (canGoForward)
            position++;
    }
    property var pending: []
    property bool deepScan: false
    property bool scoped: false // only a quick wheel selection is listed

    property var scannedFiles: []
    signal stale
    property bool scanning: false
    property bool processing: false
    property bool requestedDeep: false
    property string notice: ""
    readonly property bool busy: scanning || processing

    function scan(folders, deep, only = false) {
        if (busy)
            return;
        scoped = only;
        if (!folders.length) {
            pending = [];
            scannedFiles = [];
            return;
        }
        requestedDeep = deep;
        scanning = true;
        FileTools.scan(JSON.stringify(folders), deep);
    }

    // The page saved its results to disk. A running job still needs its folders.
    // ponytail: a job that ends off-page keeps its results until the next visit.
    function release() {
        if (busy)
            return;
        pending = [];
        scannedFiles = [];
    }

    function cancelScan() {
        if (!scanning)
            return;
        FileTools.cancel();
        scanning = false;
    }

    function process(target, layout, moving, files) {
        if (busy || !files.length)
            return;
        processing = true;
        const urls = new Set(files.map(f => f.url));
        Organizer.process(JSON.stringify({
            target,
            layout,
            moving,
            files,
            expect: scannedFiles.filter(f => urls.has(f.url)).map(f => ({
                        urls: [f.url],
                        size: f.size,
                        mtime: f.mtime
                    }))
        }));
    }

    readonly property Connections fileEvents: Connections {
        target: FileTools
        function onScanned(report) {
            if (!neat.scanning)
                return;
            const result = JSON.parse(report);
            if (result.cancelled) {
                neat.scanning = false;
                return;
            }
            if (result.folders.length) {
                const last = result.folders[result.folders.length - 1];
                if (!neat.pending.includes(last))
                    neat.navigate(last);
                neat.deepScan = neat.requestedDeep;
                neat.scannedFiles = result.files;
                neat.pending = result.folders;
            }
            // Clear last so the progress dialog stays open while results load.
            neat.scanning = false;
            if (result.error)
                neat.notice += (neat.notice ? "\n" : "") + qsTr("Skipped %1 unreadable entries. %2").arg(result.skipped).arg(result.error);
        }
        function onFailed(message) {
            if (message === "File no longer exists")
                neat.stale();
            else
                neat.notice = message;
        }
    }

    readonly property Connections processEvents: Connections {
        target: Organizer
        function onFinished(report) {
            const result = JSON.parse(report);
            neat.processing = false;
            if (result.stale) {
                neat.stale();
                return;
            }
            if (result.total === undefined) {
                neat.notice = result.error;
                return;
            }
            neat.notice = (result.moving ? qsTr("Moved %1 of %2 files.") : qsTr("Copied %1 of %2 files.")).arg(result.done).arg(result.total) + (result.error ? "\n" + result.error : "");
            if (!result.moving || !result.done)
                return;
            if (neat.scoped) {
                const moved = new Set(result.completed);
                neat.scannedFiles = neat.scannedFiles.filter(f => !moved.has(f.url));
            } else
                neat.scan(neat.pending, neat.deepScan);
        }
    }

    function foldersWith(urls) {
        const next = pending.slice();
        for (const url of urls) {
            const value = url.toString();
            if (!value.startsWith("file:///"))
                continue;
            if (!next.includes(value))
                next.push(value);
        }
        return next;
    }

    function displayPath(url) {
        return decodeURIComponent(url.toString().replace(/^file:\/\/\/?([A-Za-z]:\/)/, "$1").replace(/^file:\/\//, ""));
    }
}
