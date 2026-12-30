pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import fartools
import "../../composables"
import "../../components/global" as Global
import "../../components/sync"

ColumnLayout {
    id: review
    required property var bindings
    required property var initialId
    property var binding: bindings.find(b => b.id === initialId)
    signal editFolders(var item)
    signal back
    signal updated(var item)
    property var result: null
    property var selected: new Set()
    property var progress: ({})
    property var totals: []
    property string phase: ""
    property string issue: ""
    property string query: ""
    property var request: null
    readonly property bool busy: phase !== ""
    readonly property bool writing: phase === "sync" || phase === "remove"
    readonly property var filtered: {
        if (!result)
            return [];
        const partial = mode.currentIndex === 0;
        const list = result.entries.filter(e => e.missing === partial && e.path.toLowerCase().includes(query));
        const order = controls.sortIndex;
        const field = order < 4 ? "size" : "mtime";
        const direction = order % 2 ? -1 : 1;
        return list.sort((a, b) => {
            if (order < 2)
                return direction * a.path.localeCompare(b.path);
            return direction * (b[field] - a[field]);
        });
    }
    spacing: height < 560 ? 8 : 12
    NumberAnimation on opacity {
        from: 0
        to: 1
        duration: 400
        easing.type: Easing.OutCubic
    }
    property var saved: null
    function capture() {
        return {
            result,
            issue,
            query: controls.query,
            sort: controls.sortIndex,
            mode: mode.currentIndex,
            limit: table.limitIndex,
            page: table.page,
            selected: Array.from(selected)
        };
    }
    Component.onCompleted: {
        if (!saved) {
            scan(false);
            return;
        }
        const state = saved;
        issue = state.issue;
        controls.query = state.query;
        debounce.stop();
        query = state.query.trim().toLowerCase();
        controls.sortIndex = state.sort;
        mode.currentIndex = state.mode;
        result = state.result;
        table.limitIndex = state.limit;
        table.page = Math.min(state.page, table.pages - 1);
        selected = new Set(state.selected);
    }
    Component.onDestruction: SyncTools.cancel()

    function scan(quick, message = "") {
        phase = quick ? "quick" : "review";
        progress = {};
        issue = message;
        result = null;
        totals = [];
        selected = new Set();
        table.page = 0;
        const folders = JSON.stringify(binding.paths);
        if (quick)
            SyncTools.inspect(folders, true);
        else
            SyncTools.review(folders);
    }
    function cancel() {
        SyncTools.cancel();
        if (writing)
            scan(false, qsTr("Stopped. Completed changes were kept."));
        else {
            phase = "";
            issue = qsTr("Scan cancelled.");
        }
    }
    function toggle(items) {
        const remove = items.every(e => selected.has(e.path));
        const next = new Set(selected);
        for (const entry of items) {
            if (remove)
                next.delete(entry.path);
            else
                next.add(entry.path);
        }
        selected = next;
    }
    function confirm(action, paths, source = -1, target = -1, missingOnly = false) {
        if (busy || !result || !paths.length)
            return;
        request = {
            action,
            paths,
            source,
            target,
            missingOnly
        };
        confirmation.open();
    }
    function apply() {
        phase = request.action;
        issue = "";
        progress = {};
        // An interrupted write must not leave the index claiming a verified snapshot.
        updated(Object.assign({}, binding, {
            pending: true,
            differences: 0
        }));
        const expect = {};
        const paths = new Set(request.paths);
        for (const entry of result.entries) {
            if (paths.has(entry.path))
                expect[entry.path] = entry.records;
        }
        // `folders` rebuilds a review the backend no longer holds.
        SyncTools.applyChanges(JSON.stringify(Object.assign({
            folders: binding.paths,
            expect
        }, request)));
    }
    Connections {
        target: FileTools
        function onFailed(message) {
            if (message === "File no longer exists")
                staleDialog.open();
            else
                review.issue = message;
        }
    }
    Connections {
        target: SyncTools
        function onProgress(update) {
            if (!review.busy)
                return;
            const event = JSON.parse(update);
            review.progress = event;
            if (event.files !== undefined)
                review.totals = review.totals.concat(event);
        }
        function onChanged(report) {
            if (!review.writing)
                return;
            const data = JSON.parse(report);
            if (data.stale) {
                review.phase = "";
                staleDialog.open();
                return;
            }
            review.scan(false, data.error ?? "");
        }
        function onCompared(report) {
            if (!review.busy || review.writing)
                return;
            const quick = review.phase === "quick";
            const data = JSON.parse(report);
            review.phase = "";
            if (data.error) {
                review.issue = data.error;
                return;
            }
            if (quick) {
                const sizes = review.totals.map(t => t.bytes);
                const largest = Math.max(...sizes);
                if (!largest || (largest - Math.min(...sizes)) / largest < 0.01)
                    similar.open();
                else
                    review.scan(false);
                return;
            }
            for (const entry of data.entries) {
                entry.size = Math.max(...entry.records.map(r => r?.size ?? 0));
                entry.mtime = entry.records[entry.newest].mtime;
            }
            review.result = data;
            if (!data.missing && data.conflicts)
                mode.currentIndex = 1;
            else if (!data.conflicts)
                mode.currentIndex = 0;
            // Keep the full review transient, never serialize file records into Settings.
            const item = Object.assign({}, review.binding, {
                files: data.files,
                bytes: data.bytes,
                differences: data.differences,
                missing: data.missing,
                conflicts: data.conflicts,
                examples: data.examples,
                pending: false,
                quick: false
            });
            review.binding = item;
            review.updated(item);
        }
    }
    Timer {
        id: debounce
        interval: 250
        onTriggered: {
            review.query = controls.query.trim().toLowerCase();
            review.selected = new Set();
            table.page = 0;
        }
    }
    Global.StaleDialog {
        id: staleDialog
        onRescan: review.scan(false)
    }
    CompareSummary {
        Layout.fillWidth: true
        binding: review.binding
        busy: review.busy
        result: review.result
        expanded: review.height >= 500
        onBack: review.back()
        onFailed: message => review.issue = message
        onRescan: review.scan(true)
        onEditFolders: review.editFolders(review.binding)
    }
    RowLayout {
        visible: !!review.issue
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            text: review.issue
            textFormat: Text.PlainText
            color: Theme.error
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
        }
        Global.ActionToolButton {
            text: qsTr("Dismiss")
            icon.source: "../../assets/icons/x.svg"
            Global.HoverTip {}
            onClicked: review.issue = ""
        }
    }
    Global.CardPane {
        visible: review.busy || !review.result
        Layout.fillWidth: true
        Layout.fillHeight: true
        padding: 16
        Material.background: Theme.panel
        Material.roundedScale: Material.LargeScale
        Material.elevation: 0
        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(520, parent.width)
            spacing: 12
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                font.pixelSize: Theme.type.titleMedium
                elide: Text.ElideMiddle
                text: !review.busy ? qsTr("No deep comparison available") : review.writing ? (review.phase === "remove" ? qsTr("Removing: %1") : qsTr("Copying: %1")).arg(review.progress.path ?? "") : review.progress.total ? qsTr("Comparing file contents…") : qsTr("Scanning folder %1 of %2").arg((review.progress.index ?? 0) + 1).arg(review.binding.paths.length)
            }
            ProgressBar {
                id: operationProgress
                Layout.fillWidth: true
                visible: review.busy
                indeterminate: !review.progress.total
                value: review.progress.totalBytes ? review.progress.bytes / review.progress.totalBytes : (review.progress.done ?? 0) / (review.progress.total || 1)
            }
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                color: Theme.surfaceVariantText
                visible: review.busy
                text: review.progress.total ? qsTr("%1 / %2 files · %3%").arg(review.progress.done).arg(review.progress.total).arg((100 * operationProgress.value).toFixed(1)) + (review.progress.totalBytes ? " · " + Qt.locale().formattedDataSize(review.progress.bytes) + " / " + Qt.locale().formattedDataSize(review.progress.totalBytes) : "") : review.writing ? qsTr("Checking files…") : Neat.displayPath(review.binding.paths[review.progress.index ?? 0] ?? "")
            }
            Global.Button {
                Layout.alignment: Qt.AlignHCenter
                text: review.busy ? qsTr("Cancel") : qsTr("Deep scan")
                onClicked: review.busy ? review.cancel() : review.scan(false)
            }
        }
    }
    component BatchButton: Global.Button {
        id: batch
        Layout.preferredHeight: 32
        topInset: 0
        bottomInset: 0
        verticalPadding: 0
        leftPadding: 12
        rightPadding: 16
        spacing: 4
        icon.width: 16
        icon.height: 16
        font.pixelSize: Theme.type.labelMedium
        Material.elevation: 0
        visible: review.selected.size > 0
        Global.PressFeedback {
            control: batch
            pressedScale: 0.94
        }
    }
    GridLayout {
        Layout.fillWidth: true
        visible: !!review.result && !review.busy
        columns: review.width < (review.selected.size ? 928 : 760) ? 1 : 2
        rowSpacing: 8
        columnSpacing: 12
        Global.ResultControls {
            id: controls
            Layout.fillWidth: true
            Layout.maximumWidth: 420
            options: [qsTr("Name (A–Z)"), qsTr("Name (Z–A)"), qsTr("Size (largest)"), qsTr("Size (smallest)"), qsTr("Date (newest)"), qsTr("Date (oldest)")]
            onQueryChanged: debounce.restart()
            onSorted: index => sortIndex = index
            onSortIndexChanged: table.page = 0
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Item {
                Layout.fillWidth: true
            }
            TabBar {
                id: mode
                Layout.preferredWidth: 196
                Layout.preferredHeight: 32
                Material.background: "transparent"
                Material.elevation: 0
                Global.ModeTab {
                    text: qsTr("Partial")
                }
                Global.ModeTab {
                    text: qsTr("Conflicts")
                }
                onCurrentIndexChanged: {
                    review.selected = new Set();
                    table.page = 0;
                }
            }
            BatchButton {
                text: qsTr("Remove (%1)").arg(review.selected.size)
                icon.source: "../../assets/icons/trash.svg"
                Material.foreground: Theme.error
                flat: true
                onClicked: review.confirm("remove", Array.from(review.selected))
            }
            BatchButton {
                text: qsTr("Sync (%1)").arg(review.selected.size)
                icon.source: "../../assets/icons/sync-rounded.svg"
                Material.background: Theme.primaryFill
                Material.foreground: Theme.primaryText
                onClicked: review.confirm("sync", Array.from(review.selected))
            }
        }
    }
    CompareTable {
        id: table
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: !!review.result && !review.busy
        rows: review.filtered
        roots: review.binding.paths
        selected: review.selected
        sortIndex: controls.sortIndex
        emptyText: review.query ? qsTr("No matching files") : mode.currentIndex ? qsTr("No conflicting files") : qsTr("No missing files")
        onToggle: items => review.toggle(items)
        onSortName: controls.sortIndex = controls.sortIndex === 0 ? 1 : 0
        onFailed: message => review.issue = message
        onRequest: (action, paths, source, target, missingOnly) => review.confirm(action, paths, source, target, missingOnly)
    }
    Global.Dialog {
        id: similar
        title: qsTr("Locations look similar")
        implicitWidth: Math.min(480, parent.width - 32)
        contentItem: ColumnLayout {
            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: qsTr("Folder sizes differ by less than 1%. Only a deep scan verifies file contents.")
            }
            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(count, 6) * 32
                model: review.totals
                clip: true
                ScrollBar.vertical: Global.ScrollThumb {}
                delegate: Label {
                    required property var modelData
                    width: ListView.view.width
                    height: 32
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    text: Neat.displayPath(review.binding.paths[modelData.index] ?? "") + " · " + qsTr("%1 files").arg(modelData.files) + " · " + Qt.locale().formattedDataSize(modelData.bytes)
                }
            }
        }
        footer: DialogButtonBox {
            Global.Button {
                text: qsTr("Skip deep scan")
                flat: true
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
            Global.Button {
                text: qsTr("Deep scan anyway")
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
        onAccepted: review.scan(false)
    }
    Global.Dialog {
        id: confirmation
        readonly property bool removing: review.request?.action === "remove"
        title: removing ? qsTr("Remove files permanently?") : qsTr("Sync files?")
        implicitWidth: Math.min(520, parent.width - 32)
        contentItem: ColumnLayout {
            spacing: 12
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: {
                    const req = review.request;
                    if (!req)
                        return "";
                    const target = req.target < 0 ? qsTr("all linked locations") : Neat.displayPath(review.binding.paths[req.target]);
                    if (confirmation.removing)
                        return qsTr("Permanently delete the listed files from %1. This cannot be undone.").arg(target);
                    const source = req.source < 0 ? qsTr("the newest copy of each file") : Neat.displayPath(review.binding.paths[req.source]);
                    return req.missingOnly ? qsTr("Copy from %1 to missing locations in %2. Existing files will not be replaced.").arg(source).arg(target) : qsTr("Use %1 across all linked locations. Other versions of the listed files will be replaced.").arg(source);
                }
            }
            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(count, 6) * 28
                clip: true
                model: review.request?.paths ?? []
                ScrollBar.vertical: Global.ScrollThumb {}
                delegate: Label {
                    id: pathLabel
                    required property string modelData
                    width: ListView.view.width
                    height: 28
                    textFormat: Text.PlainText
                    text: modelData
                    elide: Text.ElideMiddle
                    HoverHandler {
                        id: fileHover
                    }
                    Global.HoverTip {
                        visible: fileHover.hovered
                        text: pathLabel.text
                    }
                }
            }
        }
        footer: DialogButtonBox {
            Global.Button {
                text: qsTr("Cancel")
                flat: true
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
            Global.Button {
                text: confirmation.removing ? qsTr("Remove files") : qsTr("Sync files")
                Material.foreground: confirmation.removing ? Theme.error : Theme.primary
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
        onAccepted: review.apply()
    }
}
