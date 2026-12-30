pragma ComponentBehavior: Bound
import QtQuick
import QtCore
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import fartools
import "../composables"
import "../components/global" as Global
import "../components/layout"
import "../components/hunt"

Pane {
    id: page
    property bool expanded: true
    leftPadding: expanded ? 4 : 16
    Behavior on leftPadding {
        NumberAnimation {
            duration: 400
            easing.type: Easing.InOutCubic
        }
    }
    rightPadding: 16
    topPadding: 0
    bottomPadding: 16
    Material.background: "transparent"

    readonly property url home: StandardPaths.writableLocation(StandardPaths.HomeLocation)
    property var history: [home.toString()]
    property int cursor: 0
    readonly property url location: history[cursor]
    readonly property bool canGoBack: cursor > 0
    readonly property bool canGoForward: cursor + 1 < history.length
    function back() {
        if (canGoBack)
            cursor--;
    }
    function forward() {
        if (canGoForward)
            cursor++;
    }
    function navigate(url) {
        if (location.toString() === url.toString())
            return;
        history = history.slice(0, cursor + 1).concat(url.toString());
        cursor++;
    }

    property var options: null
    property var report: null
    property var progress: ({})
    property string phase: ""
    property string notice: ""
    property var request: null
    readonly property bool busy: phase !== ""
    readonly property HuntReview review: stack.currentItem as HuntReview
    function browse(index = -1) {
        picker.replaceIndex = index;
        picker.currentFolder = index < 0 ? location : report.folders[index];
        picker.open();
    }
    function clear() {
        HuntTools.cancel();
        phase = "";
        report = null;
        options = null;
    }
    function start(config) {
        if (!config.folders.length) {
            clear();
            return;
        }
        options = config;
        progress = {};
        phase = "scan";
        HuntTools.scan(JSON.stringify(config));
    }
    // Whole folders again: drops the quick wheel's `only` limit.
    function rescan(folders) {
        start(Object.assign({}, review.settings, {
            folders,
            only: []
        }));
    }
    Component.onDestruction: {
        cache.save();
        HuntTools.cancel();
    }
    property var savedView: null
    Global.PageState {
        id: cache
        key: "hunt"
        locked: page.busy
        open: intent => page.start({
                folders: intent.urls,
                only: intent.kind === "folders" ? [] : intent.urls,
                visual: intent.action === 1,
                // HuntDetection's Balanced preset.
                preset: 2,
                quick: false,
                threshold: 12,
                aspect: 15
            })
        capture: () => ({
                    history: page.history,
                    cursor: page.cursor,
                    options: page.review?.options ?? page.options,
                    report: page.report,
                    view: page.review?.capture() ?? null
                })
        apply: saved => {
            if (!saved)
                return;
            page.cursor = 0;
            page.history = saved.history;
            page.cursor = saved.cursor;
            page.options = saved.options;
            page.savedView = saved.view;
            page.report = saved.report;
            page.savedView = null;
        }
    }
    Connections {
        target: HuntTools
        function onProgress(update) {
            page.progress = JSON.parse(update);
        }
        function onFinished(payload) {
            const result = JSON.parse(payload);
            page.phase = "";
            if (result.error) {
                page.report = null;
                page.notice = [page.notice, result.error].filter(Boolean).join("\n");
                return;
            }
            page.options = Object.assign({}, page.options, {
                folders: result.folders
            });
            page.report = result;
            if (result.folders.length)
                page.navigate(result.folders[result.folders.length - 1]);
            cache.saveSoon();
        }
        function onChanged(payload) {
            const result = JSON.parse(payload);
            if (result.stale) {
                page.phase = "";
                staleDialog.open();
                return;
            }
            page.notice = [result.error, result.quarantine ? qsTr("Quarantined files and their recovery list are in:\n%1").arg(result.quarantine) : ""].filter(Boolean).join("\n");
            page.start(page.options);
        }
    }
    Connections {
        target: FileTools
        function onFailed(message) {
            if (message === "File no longer exists")
                staleDialog.open();
            else
                page.notice = message;
        }
    }
    Dialogs.FolderDialog {
        id: picker
        title: qsTr("Choose folder")
        property int replaceIndex: -1
        onAccepted: {
            const folders = (page.report?.folders ?? []).slice();
            const folder = selectedFolder.toString();
            if (replaceIndex < 0)
                folders.push(folder);
            else
                folders[replaceIndex] = folder;
            if (page.review?.options.visual)
                page.rescan(Array.from(new Set(folders)));
            else
                choices.choose(folders, page.options);
        }
    }
    Global.StaleDialog {
        id: staleDialog
        onRescan: page.start(page.review.settings)
    }
    HuntScanDialog {
        id: choices
        onScan: config => page.start(config)
    }
    Global.Dialog {
        visible: page.busy
        title: page.phase !== "scan" ? qsTr("Updating files…") : page.options?.visual ? qsTr("Scanning photos…") : qsTr("Scanning folders…")
        implicitWidth: 380
        closePolicy: Popup.NoAutoClose
        standardButtons: page.phase === "scan" ? Dialog.Cancel : Dialog.NoButton
        onRejected: page.clear()
        contentItem: ColumnLayout {
            Label {
                visible: !!page.progress.total
                text: page.options?.visual && page.phase === "scan" ? qsTr("%1 of %2 images · %3%").arg(page.progress.done ?? 0).arg(page.progress.total ?? 0).arg(Math.floor(100 * (page.progress.done ?? 0) / (page.progress.total || 1))) : qsTr("%1 of %2 files").arg(page.progress.done ?? 0).arg(page.progress.total ?? 0)
                font.pixelSize: Theme.type.labelMedium
            }
            Label {
                Layout.fillWidth: true
                visible: page.phase === "scan" && !!page.progress.name
                text: page.progress.name ?? ""
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                font.pixelSize: Theme.type.labelMedium
                color: Theme.surfaceVariantText
            }
            ProgressBar {
                Layout.fillWidth: true
                indeterminate: !page.progress.total || (page.phase === "scan" && !page.progress.done)
                value: (page.progress.done ?? 0) / (page.progress.total || 1)
            }
        }
    }
    Global.Dialog {
        visible: !!page.notice && !page.busy
        title: qsTr("Hunt")
        implicitWidth: 460
        standardButtons: Dialog.Ok
        onClosed: page.notice = ""
        contentItem: Label {
            text: page.notice
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font.pixelSize: Theme.type.labelLarge
        }
    }
    Global.Dialog {
        id: confirm
        readonly property bool deleting: page.request?.action === "delete"
        title: deleting ? qsTr("Permanently delete files?") : qsTr("Quarantine files?")
        implicitWidth: 480
        standardButtons: Dialog.Ok | Dialog.Cancel
        onOpened: {
            standardButton(Dialog.Ok).text = deleting ? qsTr("Delete forever") : qsTr("Quarantine");
            standardButton(Dialog.Ok).Material.foreground = deleting ? Theme.error : Theme.primary;
        }
        onAccepted: {
            page.progress = {};
            page.phase = page.request.action;
            // Every file of a touched group: the copy being kept matters too.
            const urls = new Set(page.request.urls);
            const expect = page.report.groups.filter(g => g.files.some(f => urls.has(f.url))).reduce((all, g) => all.concat(g.files.map(f => ({
                            urls: [f.url],
                            size: f.size,
                            mtime: f.mtime
                        }))), []);
            // `scan` rebuilds a review the backend no longer holds.
            HuntTools.apply(JSON.stringify(Object.assign({
                expect,
                scan: page.review.settings
            }, page.request)));
        }
        onClosed: page.request = null
        contentItem: ColumnLayout {
            spacing: 12
            Label {
                Layout.fillWidth: true
                readonly property int count: page.request?.urls.length ?? 0
                text: confirm.deleting ? (count === 1 ? qsTr("Delete the selected file from disk? This cannot be undone.") : qsTr("Delete %1 selected files from disk? This cannot be undone.").arg(count)) : (count === 1 ? qsTr("Move the selected file to quarantine and save its original path?") : qsTr("Move %1 selected files to quarantine and save their original paths?").arg(count))
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.type.labelLarge
            }
            ListView {
                id: paths
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(168, count * 28)
                model: page.request?.urls ?? []
                clip: true
                ScrollBar.vertical: Global.ScrollThumb {}
                delegate: Label {
                    required property string modelData
                    width: paths.width - 12
                    height: 28
                    text: Neat.displayPath(modelData)
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    color: Theme.surfaceVariantText
                    font.pixelSize: Theme.type.labelMedium
                }
            }
        }
    }
    StackView {
        id: stack
        anchors.fill: parent
        initialItem: chooseView
        replaceEnter: Transition {
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: 400
                easing.type: Easing.InOutSine
            }
        }
        replaceExit: Transition {
            NumberAnimation {
                property: "opacity"
                from: 1
                to: 0
                duration: 400
                easing.type: Easing.InOutSine
            }
        }
    }
    onReportChanged: {
        if (report)
            stack.replace(options.visual ? imageView : resultView, {
                report,
                options,
                saved: savedView
            });
        else
            stack.replace(chooseView);
    }
    Component {
        id: chooseView
        FolderPicker {
            navigation: page
            prompt: qsTr("Drop folders to hunt duplicates")
            description: qsTr("Compare file contents or find similar photos across folders and subfolders.")
            onBrowse: page.browse()
            onChoose: urls => choices.choose(urls, page.options)
        }
    }
    Component {
        id: resultView
        HuntResults {}
    }
    Component {
        id: imageView
        HuntImageResults {}
    }
    Connections {
        target: page.review
        function onAdd() {
            page.browse();
        }
        function onReplaceFolder(index) {
            page.browse(index);
        }
        function onOpenFailed(message) {
            page.notice = message;
        }
        function onConfigure() {
            choices.choose(page.report.folders, page.review.settings);
        }
        function onRescan() {
            page.rescan(page.report.folders);
        }
        function onClear() {
            page.clear();
        }
        function onRemove(index) {
            page.rescan(page.report.folders.filter((_, i) => i !== index));
        }
        function onProcess(action, urls) {
            page.request = {
                action,
                urls
            };
            confirm.open();
        }
    }
}
