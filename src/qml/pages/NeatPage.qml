pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import "../composables"
import "../components/global" as Global
import "../components/layout"
import "../components/neat"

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

    function chooseFolder() {
        picker.currentFolder = Neat.location;
        picker.open();
    }

    Dialogs.FolderDialog {
        id: picker
        title: qsTr("Choose folder")
        onAccepted: scanMode.choose([selectedFolder])
    }

    ScanModeDialog {
        id: scanMode
    }

    Global.StaleDialog {
        id: staleDialog
        onRescan: Neat.scan(Neat.pending, Neat.deepScan)
    }
    Connections {
        target: Neat
        function onStale() {
            staleDialog.open();
        }
    }

    Global.Dialog {
        // Large scans keep building the results view after the worker finishes.
        visible: Neat.busy || (resultsLoader.status === Loader.Loading && !cache.busy)
        closePolicy: Popup.NoAutoClose
        title: Neat.processing ? qsTr("Organizing files…") : qsTr("Scanning folders…")
        width: 360
        standardButtons: Neat.scanning ? Dialog.Cancel : Dialog.NoButton
        onRejected: if (Neat.scanning)
            Neat.cancelScan()
        contentItem: ProgressBar {
            indeterminate: visible
        }
    }
    Global.Dialog {
        visible: !!Neat.notice && !Neat.busy
        title: qsTr("Neat")
        width: 480
        standardButtons: Dialog.Ok
        onClosed: Neat.notice = ""
        contentItem: Label {
            text: Neat.notice
            textFormat: Text.PlainText
            font.pixelSize: Theme.type.labelLarge
            wrapMode: Text.Wrap
            maximumLineCount: 10
            elide: Text.ElideMiddle
        }
    }

    // Keep the results intact until their last visible frame when clearing folders.
    property bool clearing: false
    Component.onDestruction: {
        if (clearing)
            Neat.scan([], false);
        cache.save();
        // Later, so this page's bindings do not rebuild the picker while it dies.
        if (cache.ready)
            Qt.callLater(Neat.release);
    }
    property var savedView: null
    Global.PageState {
        id: cache
        key: "neat"
        locked: Neat.busy || page.clearing
        open: intent => {
            Neat.scan(intent.urls, intent.kind !== "files", intent.kind !== "folders");
        }
        capture: () => ({
                    history: Neat.history,
                    position: Neat.position,
                    folders: Neat.pending,
                    deep: Neat.deepScan,
                    scoped: Neat.scoped,
                    files: Neat.scannedFiles,
                    view: (resultsLoader.item as Results)?.capture() ?? page.savedView
                })
        apply: saved => {
            // Results of a job that outlived the page are newer than the file.
            if (saved && !Neat.busy && !Neat.pending.length) {
                Neat.position = 0;
                Neat.history = saved.history;
                Neat.position = saved.position;
                Neat.deepScan = saved.deep;
                Neat.scoped = !!saved.scoped;
                Neat.scannedFiles = saved.files;
                page.savedView = saved.view;
                busy = saved.folders.length > 0;
                Neat.pending = saved.folders;
            }
            page.resultsOpacity = page.showingResults ? 1 : 0;
        }
    }
    Connections {
        target: Neat
        function onScannedFilesChanged() {
            if (cache.ready)
                cache.saveSoon();
        }
    }
    readonly property bool showingResults: Neat.pending.length > 0 && !clearing
    property real resultsOpacity: 0

    // Build the incoming view before starting the animation clock.
    function startFade() {
        if ((showingResults ? resultsLoader : pickerLoader).status !== Loader.Ready)
            return;
        fade.to = showingResults ? 1 : 0;
        if (resultsOpacity !== fade.to)
            fade.restart();
    }
    NumberAnimation {
        id: fade
        target: page
        property: "resultsOpacity"
        duration: 400
        easing.type: Easing.InOutSine
        onFinished: {
            if (page.clearing && page.resultsOpacity === 0) {
                Neat.scan([], false);
                page.clearing = false;
            }
        }
    }

    Loader {
        id: pickerLoader
        anchors.fill: parent
        sourceComponent: pickerView
        opacity: 1 - page.resultsOpacity
        active: cache.ready && (!page.showingResults || opacity > 0)
        asynchronous: page.clearing
        layer.enabled: fade.running
        onLoaded: Qt.callLater(page.startFade)
    }
    Loader {
        id: resultsLoader
        anchors.fill: parent
        sourceComponent: selectedView
        opacity: page.resultsOpacity
        active: page.showingResults || opacity > 0
        asynchronous: true
        layer.enabled: fade.running
        onLoaded: {
            page.savedView = null;
            cache.busy = false;
            Qt.callLater(page.startFade);
        }
    }
    // Disabling the loaders would flash Material's disabled colours at both ends.
    MouseArea {
        anchors.fill: parent
        visible: page.clearing || page.showingResults !== (page.resultsOpacity === 1) || fade.running
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
    }

    Component {
        id: selectedView
        Results {
            folders: Neat.pending
            restored: page.savedView
            onAddFolder: page.chooseFolder()
            onRemoveFolder: index => {
                if (Neat.pending.length === 1)
                    page.clearing = true;
                else
                    Neat.scan(Neat.pending.filter((_, i) => i !== index), Neat.deepScan);
            }
            onClearFolders: page.clearing = true
        }
    }

    Component {
        id: pickerView
        ColumnLayout {
            spacing: 2
            Presets {
                Layout.fillWidth: true
            }

            FolderPicker {
                navigation: Neat
                onBrowse: page.chooseFolder()
                onChoose: urls => scanMode.choose(urls)
            }
        }
    }
}
