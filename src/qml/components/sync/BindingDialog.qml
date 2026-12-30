pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Controls.impl as Impl
import QtQuick.Dialogs as Dialogs
import fartools
import "../../composables"
import "../global" as Global

Global.Dialog {
    id: dialog
    property var record: null
    property bool editing: true
    property var paths: []
    property string issue: ""
    signal saved(var item)
    signal review(var item)
    property int step: 0
    property bool busy: false
    property var scans: []
    property var progress: null
    readonly property bool choosing: editing && step === 0
    property bool finished: false
    readonly property bool valid: !!nameField.text.trim() && paths.length >= 2
    readonly property bool compact: height < 500
    readonly property real gap: {
        if (busy || scans.length !== paths.length || !scans.length)
            return 0;
        const sizes = scans.map(row => row.bytes);
        const max = Math.max(...sizes);
        return max ? 100 * (max - Math.min(...sizes)) / max : 0;
    }
    title: !editing ? record?.name ?? "" : choosing ? (record ? qsTr("Edit Virtual Binding") : qsTr("Create Virtual Binding")) : issue ? qsTr("Scan failed") : step === 1 ? (busy ? qsTr("Quick Scan…") : qsTr("Quick Scan Results")) : busy ? qsTr("Deep Scan…") : record?.differences ? qsTr("Conflicts Detected") : qsTr("Ready to Use!")
    width: Math.min(520, parent.width - 32)
    height: Math.min(580, parent.height - 32)
    padding: 0
    spacing: 0
    focus: true

    function resetDraft(item, edit) {
        record = item;
        editing = edit;
        finished = false;
        step = 0;
        scans = [];
        progress = null;
        issue = "";
        nameField.text = item?.name ?? "";
        paths = item?.paths ?? [];
    }
    function show(item, edit) {
        resetDraft(item, edit);
        Places.refresh();
        open();
        if (edit)
            nameField.forceActiveFocus();
    }
    function wheelDraft(urls) {
        resetDraft(null, true);
        for (const url of urls) {
            add(url);
            if (issue) {
                open();
                return null;
            }
        }
        return draft();
    }
    function add(url) {
        const value = url.toString();
        if (!value.startsWith("file:/")) {
            issue = qsTr("Choose a local folder or mounted volume.");
            return;
        }
        const key = value.replace(/\/$/, "");
        for (const path of paths) {
            const existing = path.replace(/\/$/, "");
            if (key === existing || key.startsWith(existing + "/") || existing.startsWith(key + "/")) {
                issue = key === existing ? qsTr("This location is already linked.") : qsTr("Choose folders that do not contain each other.");
                return;
            }
        }
        paths = paths.concat(value);
        if (!nameField.text.trim())
            nameField.text = folderName(paths[0]);
        locations.positionViewAtEnd();
    }
    function folderName(url) {
        const path = Neat.displayPath(url).replace(/\/$/, "");
        return path.split("/").pop() || "/";
    }
    function totals(row) {
        return qsTr("%1 files • %2").arg(row.files).arg(Qt.locale().formattedDataSize(row.bytes));
    }
    function rescan(item) {
        show(item, true);
        scan(true);
    }
    function scan(quick) {
        issue = "";
        progress = null;
        scans = [];
        busy = true;
        step = quick ? 1 : 2;
        SyncTools.inspect(JSON.stringify(paths), quick);
    }
    function stop() {
        if (busy)
            SyncTools.cancel();
        busy = false;
    }
    onAboutToHide: stop()
    Component.onDestruction: stop()
    function finish(result, quick) {
        record = Object.assign(draft(), result, {
            quick
        });
        step = 2;
        finished = true;
        saved(record);
    }
    function saveEdit() {
        const item = draft();
        const changed = JSON.stringify(paths) !== JSON.stringify(record.paths);
        saved(changed ? Object.assign(item, {
            pending: true,
            files: 0,
            bytes: 0,
            differences: 0
        }) : Object.assign({}, record, item));
        close();
    }
    Connections {
        target: SyncTools
        function onProgress(update) {
            if (!dialog.busy)
                return;
            const row = JSON.parse(update);
            dialog.progress = row;
            if (row.files !== undefined)
                dialog.scans = dialog.scans.concat(row);
        }
        function onCompared(report) {
            if (!dialog.busy)
                return;
            const result = JSON.parse(report);
            if (result.error)
                dialog.issue = result.error;
            else if (dialog.step === 2)
                dialog.finish(result, false);
            dialog.busy = false;
        }
    }
    function draft() {
        const drives = Places.snapshot ? JSON.parse(Places.snapshot).drives : [];
        const volumes = paths.filter(path => drives.some(d => d.url.replace(/\/$/, "") === path.replace(/\/$/, ""))).length;
        return {
            id: record?.id ?? Date.now(),
            name: nameField.text.trim(),
            paths,
            type: !volumes ? "Folder" : volumes === paths.length ? "Volume" : "Mix"
        };
    }
    Dialogs.FolderDialog {
        id: picker
        title: qsTr("Choose a folder or mounted volume")
        onAccepted: {
            dialog.issue = "";
            dialog.add(selectedFolder);
        }
    }
    header: ColumnLayout {
        spacing: 8
        RowLayout {
            visible: dialog.editing
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.rightMargin: 24
            Layout.topMargin: dialog.compact ? 12 : 28
            spacing: 8
            Repeater {
                model: 3
                Rectangle {
                    id: track
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: 4
                    radius: 2
                    color: Theme.outlineVariant
                    property real phase: 0
                    readonly property bool active: dialog.visible && index === dialog.step && !dialog.finished && !dialog.issue
                    NumberAnimation on phase {
                        running: track.active
                        from: 0
                        to: 1
                        duration: 1200
                        loops: Animation.Infinite
                    }
                    Rectangle {
                        height: parent.height
                        width: parent.width * (track.active ? track.phase : track.index <= dialog.step ? 1 : 0)
                        radius: 2
                        color: Theme.primary
                        opacity: track.active ? 1 - track.phase * track.phase : 1
                    }
                }
            }
        }
        Global.FolderIcon {
            visible: !dialog.compact && !gapRing.visible
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 16
            Layout.bottomMargin: 12
            Layout.preferredWidth: 64
            Layout.preferredHeight: 64
        }
        Item {
            id: gapRing
            visible: !dialog.compact && dialog.step === 1 && dialog.gap > 0 && !dialog.issue
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 12
            Layout.bottomMargin: 4
            Layout.preferredWidth: 80
            Layout.preferredHeight: 80
            Shape {
                anchors.fill: parent
                ShapePath {
                    strokeWidth: 8
                    strokeColor: Theme.outlineVariant
                    fillColor: "transparent"
                    PathAngleArc {
                        centerX: 40
                        centerY: 40
                        radiusX: 36
                        radiusY: 36
                        sweepAngle: 360
                    }
                }
                ShapePath {
                    strokeWidth: 8
                    strokeColor: Theme.primary
                    fillColor: "transparent"
                    PathAngleArc {
                        centerX: 40
                        centerY: 40
                        radiusX: 36
                        radiusY: 36
                        startAngle: -90
                        sweepAngle: dialog.gap * 3.6
                    }
                }
            }
            Label {
                anchors.centerIn: parent
                text: dialog.gap.toFixed(1) + "%"
            }
        }
        Label {
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.rightMargin: 24
            horizontalAlignment: Text.AlignHCenter
            text: dialog.title
            textFormat: Text.PlainText
            elide: Text.ElideMiddle
            font.pixelSize: Theme.type.titleMedium
            color: Theme.surfaceText
        }
        Label {
            visible: dialog.editing && !dialog.choosing && !dialog.issue
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: Theme.surfaceVariantText
            text: dialog.busy ? (dialog.progress?.total ? qsTr("Comparing files…") : qsTr("Scanning %1 folders…").arg(dialog.paths.length)) : dialog.step === 1 ? (dialog.gap < 1 ? qsTr("Folders look similar — you may skip deep scan") : qsTr("Large difference detected — deep scan required")) : dialog.record?.quick ? qsTr("Quick scan only. File contents were not compared.") : dialog.record?.differences ? qsTr("%1 files differ or are missing").arg(dialog.record.differences) : dialog.finished ? dialog.totals(dialog.record) : ""
        }
        Global.CompactField {
            id: nameField
            visible: dialog.choosing
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.rightMargin: 24
            fillColor: Theme.dialogInset
            Accessible.name: qsTr("Binding name")
            hint: qsTr("e.g. Work Project")
            leadingIcon: "../../assets/icons/type.svg"
            maximumLength: 80
            onAccepted: if (dialog.valid && dialog.choosing)
                dialog.scan(true)
        }
        Rectangle {
            Layout.topMargin: dialog.compact ? 0 : 16
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.outlineVariant
        }
    }
    contentItem: ColumnLayout {
        spacing: 8
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: dialog.compact ? 12 : 24
            HoverHandler {
                id: hover
            }
            Shape {
                anchors.fill: parent
                visible: dialog.choosing && !dialog.paths.length && !drop.containsDrag
                ShapePath {
                    strokeColor: Theme.outline
                    strokeWidth: 2
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [3, 3]
                    fillColor: hover.hovered ? Theme.dialogInset : "transparent"
                    PathRectangle {
                        x: 1
                        y: 1
                        width: drop.width - 2
                        height: drop.height - 2
                        radius: Theme.radius(16)
                    }
                }
            }
            RowLayout {
                anchors.centerIn: parent
                visible: dialog.choosing && !dialog.paths.length && !drop.containsDrag
                spacing: hover.hovered ? 16 : 8
                Behavior on spacing {
                    NumberAnimation {
                        duration: 400
                    }
                }
                Global.Button {
                    flat: true
                    text: qsTr("Select Folder")
                    icon.source: "../../assets/icons/folder.svg"
                    icon.width: 20
                    icon.height: 20
                    onClicked: picker.open()
                }
                Label {
                    visible: drop.width >= 340
                    text: qsTr("or")
                    color: Theme.surfaceVariantText
                }
                Impl.IconLabel {
                    visible: drop.width >= 340
                    text: qsTr("Drag & Drop Here")
                    icon.source: "../../assets/icons/download.svg"
                    icon.width: 20
                    icon.height: 20
                    icon.color: Theme.surfaceText
                    color: Theme.surfaceText
                    spacing: 8
                }
            }
            Rectangle {
                anchors.fill: parent
                visible: drop.containsDrag
                radius: Theme.radius(16)
                color: Theme.primaryContainer
                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 24
                    Global.FolderIcon {
                        id: dropIcon
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 56
                        Layout.preferredHeight: 56
                        icon: Qt.resolvedUrl("../../assets/icons/plus.svg")
                        color: Theme.primaryFill
                        SequentialAnimation on scale {
                            running: drop.containsDrag
                            loops: Animation.Infinite
                            NumberAnimation {
                                from: 1
                                to: 1.14
                                duration: 480
                                easing.type: Easing.InOutSine
                            }
                            NumberAnimation {
                                from: 1.14
                                to: 1
                                duration: 1200
                                easing.type: Easing.InOutSine
                            }
                            onStopped: dropIcon.scale = 1
                        }
                    }
                    Label {
                        text: qsTr("Release to add folders")
                        font.pixelSize: Theme.type.titleMedium
                        color: Theme.primaryContainerText
                    }
                }
            }
            Rectangle {
                id: folderPanel
                anchors.fill: parent
                visible: dialog.choosing && dialog.paths.length > 0 && !drop.containsDrag
                radius: Theme.radius(16)
                color: Theme.dialogInset
            }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: folderPanel.visible ? 12 : 0
                visible: dialog.paths.length > 0 && !drop.containsDrag
                spacing: 8
                Label {
                    visible: !dialog.editing
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    color: Theme.surfaceVariantText
                    text: dialog.record?.differences ? qsTr("Open the locations to resolve differences, then compare again.") : dialog.record?.quick ? qsTr("File contents were not compared.") : qsTr("Files matched at the last comparison.")
                }
                RowLayout {
                    visible: dialog.finished && !!dialog.record?.differences
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    Repeater {
                        model: [qsTr("Identical"), qsTr("Missing"), qsTr("Conflicts")]
                        Rectangle {
                            id: stat
                            required property int index
                            required property string modelData
                            Layout.fillWidth: true
                            implicitHeight: 88
                            color: Theme.dialogInset
                            radius: Theme.radius(16)
                            Column {
                                anchors.centerIn: parent
                                spacing: 8
                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: stat.modelData
                                }
                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    font.pixelSize: Theme.type.titleLarge
                                    color: stat.index ? Theme.error : Theme.primary
                                    property int count: 0
                                    text: count
                                    NumberAnimation on count {
                                        running: dialog.finished && !!dialog.record?.differences
                                        from: 0
                                        duration: 500
                                        to: [dialog.record?.files - dialog.record?.differences, dialog.record?.missing, dialog.record?.conflicts][stat.index] || 0
                                    }
                                }
                            }
                        }
                    }
                }
                ListView {
                    id: locations
                    bottomMargin: folderPanel.visible ? addFolder.height + 8 : 0
                    visible: !dialog.finished || !dialog.record?.differences
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: dialog.paths
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: Global.ScrollThumb {}
                    delegate: RowLayout {
                        id: location
                        required property string modelData
                        required property int index
                        readonly property var scan: dialog.scans[index]
                        readonly property bool active: dialog.progress?.index === index && !scan
                        width: locations.width - 8
                        height: 56
                        spacing: dialog.choosing ? 0 : 4
                        BusyIndicator {
                            visible: dialog.busy && location.active
                            running: visible
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Label {
                                Layout.fillWidth: true
                                elide: Text.ElideMiddle
                                textFormat: Text.PlainText
                                font.weight: Font.Medium
                                text: dialog.folderName(location.modelData) + (dialog.choosing ? "  #" + (location.index + 1) : "")
                            }
                            Label {
                                Layout.fillWidth: true
                                elide: Text.ElideMiddle
                                textFormat: Text.PlainText
                                font.pixelSize: Theme.type.bodySmall
                                color: Theme.surfaceVariantText
                                text: location.scan ? dialog.totals(location.scan) : Neat.displayPath(location.modelData)
                            }
                        }
                        Label {
                            visible: dialog.editing && !dialog.choosing
                            color: location.scan ? Theme.primary : Theme.surfaceVariantText
                            text: location.scan ? qsTr("Done") : !location.active ? qsTr("Queued") : dialog.issue ? qsTr("Error") : qsTr("Scanning…")
                        }
                        FolderAction {
                            visible: dialog.choosing || !dialog.editing
                            text: qsTr("Open folder")
                            icon.source: "../../assets/icons/folder.svg"
                            Global.HoverTip {}
                            onClicked: if (!Qt.openUrlExternally(location.modelData))
                                dialog.issue = qsTr("Could not open this folder.")
                        }
                        FolderAction {
                            visible: dialog.choosing
                            text: qsTr("Remove folder")
                            icon.source: "../../assets/icons/trash.svg"
                            Global.HoverTip {}
                            onClicked: {
                                dialog.paths = dialog.paths.filter((_, i) => i !== location.index);
                                dialog.issue = "";
                            }
                        }
                    }
                }

                ProgressBar {
                    visible: dialog.busy
                    Layout.fillWidth: true
                    indeterminate: !dialog.progress?.total
                    value: indeterminate ? 0 : dialog.progress.done / dialog.progress.total
                }
                Label {
                    visible: dialog.busy && !!dialog.progress?.total
                    text: qsTr("%1 / %2 files").arg(dialog.progress?.done ?? 0).arg(dialog.progress?.total ?? 0)
                }
                Label {
                    visible: !dialog.editing && !!dialog.record?.differences
                    text: dialog.record?.differences > 100 ? qsTr("Differences (first 100)") : qsTr("Differences")
                    color: Theme.error
                }
                ListView {
                    id: differences
                    visible: !dialog.editing && count > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(count, 5) * 28
                    Layout.minimumHeight: 28
                    clip: true
                    model: dialog.record?.examples ?? []
                    ScrollBar.vertical: Global.ScrollThumb {}
                    delegate: Label {
                        required property string modelData
                        width: differences.width - 12
                        height: 28
                        text: modelData
                        textFormat: Text.PlainText
                        elide: Text.ElideMiddle
                        font.pixelSize: Theme.type.bodySmall
                    }
                }
            }
            Global.Button {
                id: addFolder
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                visible: folderPanel.visible
                opacity: hover.hovered || hovered || visualFocus ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: 400
                    }
                }
                height: next.Layout.preferredHeight
                topInset: 0
                bottomInset: 0
                verticalPadding: 0
                leftPadding: 12
                rightPadding: 16
                spacing: 4
                font.pixelSize: Theme.type.labelMedium
                text: qsTr("Add Folder")
                icon.source: "../../assets/icons/plus.svg"
                icon.width: 16
                icon.height: 16
                Material.background: Theme.primaryContainer
                Material.foreground: Theme.primaryContainerText
                Material.elevation: 0
                onClicked: picker.open()
            }
            DropArea {
                id: drop
                anchors.fill: parent
                enabled: dialog.choosing
                onEntered: drag => drag.accepted = drag.hasUrls && !!(drag.supportedActions & Qt.CopyAction)
                onDropped: event => {
                    dialog.issue = "";
                    for (const url of event.urls)
                        dialog.add(url);
                    event.accept(Qt.CopyAction);
                }
            }
        }
        Label {
            visible: !!dialog.issue
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.rightMargin: 24
            Layout.bottomMargin: 8
            text: dialog.issue
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            color: Theme.error
        }
    }
    component FolderAction: Global.ActionToolButton {
        Layout.preferredWidth: 40
        Layout.preferredHeight: 40
        icon.width: 16
        icon.height: 16
        padding: 0
    }
    footer: ColumnLayout {
        spacing: 0
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Theme.outlineVariant
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.rightMargin: 24
            Layout.topMargin: 16
            Layout.bottomMargin: 16
            Global.Button {
                flat: true
                visible: !dialog.finished || !!dialog.record?.differences
                enabled: dialog.step !== 1 || dialog.busy || !!dialog.issue || dialog.gap < 1
                text: !dialog.editing ? qsTr("Close") : dialog.choosing || dialog.busy ? qsTr("Cancel") : dialog.issue ? qsTr("Back") : dialog.step === 1 ? qsTr("Skip Deep Scan") : qsTr("Done")
                onClicked: {
                    if (!dialog.editing || dialog.choosing || dialog.busy || dialog.finished)
                        dialog.reject();
                    else if (dialog.issue) {
                        dialog.step = 0;
                        dialog.issue = "";
                        dialog.scans = [];
                    } else {
                        const first = dialog.scans[0];
                        dialog.finish({
                            files: first.files,
                            bytes: first.bytes,
                            differences: 0,
                            examples: []
                        }, true);
                    }
                }
            }
            Item {
                Layout.fillWidth: true
                visible: !dialog.finished || !!dialog.record?.differences
            }
            Global.Button {
                visible: dialog.choosing && !!dialog.record
                flat: true
                text: qsTr("Save")
                enabled: dialog.valid
                onClicked: dialog.saveEdit()
            }
            Global.Button {
                id: next
                Layout.fillWidth: dialog.finished && !dialog.record?.differences
                Layout.preferredHeight: 32
                topInset: 0
                bottomInset: 0
                verticalPadding: 0
                leftPadding: 16
                rightPadding: 12
                spacing: 4
                font.pixelSize: Theme.type.labelMedium
                LayoutMirroring.enabled: true
                icon.source: dialog.choosing ? "../../assets/icons/arrow-right.svg" : ""
                icon.width: 16
                icon.height: 16
                text: !dialog.editing ? qsTr("Compare again") : dialog.choosing ? (dialog.record ? qsTr("Rescan") : qsTr("Next")) : dialog.busy ? qsTr("Scanning…") : dialog.issue ? qsTr("Retry") : dialog.step === 1 ? qsTr("Deep Scan") : dialog.record?.differences ? qsTr("Review conflict") : qsTr("Done")
                enabled: !dialog.busy && (!dialog.choosing || dialog.valid)
                Material.background: enabled ? Theme.primaryFill : Theme.disabledContainer
                Material.foreground: enabled ? Theme.primaryText : Theme.disabledText
                Material.elevation: 0
                Global.PressFeedback {
                    control: next
                    pressedScale: 0.94
                }
                onClicked: {
                    if (!dialog.editing)
                        dialog.rescan(dialog.record);
                    else if (dialog.finished) {
                        dialog.close();
                        if (dialog.record.differences)
                            dialog.review(dialog.record);
                    } else
                        dialog.scan(dialog.choosing || (dialog.step === 1 && !!dialog.issue));
                }
            }
        }
    }
}
