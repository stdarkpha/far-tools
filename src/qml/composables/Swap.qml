pragma Singleton
import QtQuick
import QtCore
import fartools
import "../utils/Formats.js" as Formats
import "../components/swap/Selection.js" as Selection

// The page loader can release SwapPage while a converter is still running.
QtObject {
    id: swap
    property string pending: ""
    readonly property bool busy: pending.length > 0
    property string error: ""
    property var history: []
    readonly property Settings settings: Settings {
        id: store
        location: StandardPaths.writableLocation(StandardPaths.AppConfigLocation) + "/swap.ini"
        property string records: "[]"
    }
    Component.onCompleted: {
        try {
            const rows = JSON.parse(store.records);
            if (Array.isArray(rows))
                history = rows;
        } catch (e) {
            error = qsTr("Could not read conversion history.");
        }
    }
    function save(rows) {
        history = rows;
        store.records = JSON.stringify(rows);
    }
    property var batch: []
    property int position: 0
    signal quickFinished(string message)
    function quick(intent) {
        if (busy) {
            quickFinished(qsTr("A conversion is already running. Try again when it finishes."));
            return;
        }
        const files = Selection.batch(intent, Formats.pairs);
        if (!files) {
            quickFinished(qsTr("The selected files do not support this conversion."));
            return;
        }
        convertFiles(files);
    }
    function convert(url, pair) {
        convertFiles([
            {
                url: url.toString(),
                pair
            }
        ]);
    }
    function convertFiles(files) {
        if (busy || !files.length)
            return;
        error = "";
        batch = files;
        position = 0;
        startCurrent();
    }
    function startCurrent() {
        const file = batch[position];
        pending = file.pair;
        SwapTools.convert(file.url, pending.split(':')[1].toLowerCase(), file.expect ? JSON.stringify(file.expect) : '');
    }
    readonly property Connections results: Connections {
        target: SwapTools
        function onFinished(reportJson) {
            const report = JSON.parse(reportJson);
            swap.error = report.error;
            if (report.urls.length) {
                const now = Date.now();
                const rows = report.urls.slice(0, 24).map(url => ({
                            url,
                            pair: swap.pending,
                            time: now
                        }));
                swap.save(rows.concat(swap.history).slice(0, 24));
            }
            if (!report.error && swap.position + 1 < swap.batch.length) {
                swap.position++;
                swap.startCurrent();
                return;
            }
            if (report.error && swap.batch.length > 1)
                swap.error = qsTr("Stopped at file %1 of %2: %3").arg(swap.position + 1).arg(swap.batch.length).arg(report.error);
            const quick = !!swap.batch[0]?.expect;
            const count = swap.batch.length;
            swap.batch = [];
            swap.pending = "";
            if (quick)
                swap.quickFinished(swap.error || (count === 1 ? qsTr("Converted file saved beside the original.") : qsTr("Converted %1 files beside the originals.").arg(count)));
        }
    }
}
