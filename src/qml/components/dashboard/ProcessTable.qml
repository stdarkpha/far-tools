pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.impl as Impl
import QtQuick.Layouts
import "../global" as Global
import "../../composables"
import "Metrics.js" as Metrics

Rectangle {
    id: table
    required property var report
    required property var colors
    required property bool paused
    required property bool specsVisible
    signal processAction(string action, string targets)
    signal toggleSpecs
    signal togglePause
    property var collapsed: []
    property var expanded: []
    property string sortKey: 'cpu'
    property bool descending: true
    readonly property var groups: ['apps', 'background', 'system']
    readonly property var titles: [qsTr("Applications"), qsTr("Background processes"), qsTr("System processes")]
    readonly property var groupColors: [colors[0], Theme.hueColor(0.94), Theme.surfaceVariantText]
    readonly property var result: Metrics.grouped(report.processes ?? [], search.text, groups, collapsed, expanded, sortKey, descending)
    readonly property var columns: ['name', 'pid', 'cpu', 'gpu', 'ram', 'read', 'write']
    readonly property var headers: [qsTr("Process"), qsTr("PID"), qsTr("CPU"), qsTr("GPU"), qsTr("RAM"), qsTr("Read/s"), qsTr("Write/s")]
    readonly property var sizes: {
        const compact = width < 632;
        const others = compact ? [52, 52, 52, 64, 60, 60] : [64, 68, 68, 80, 76, 76];
        return [width - 32 - others.reduce((a, b) => a + b, 0)].concat(others);
    }
    radius: Theme.radius(20)
    color: Theme.panel
    border.width: Theme.cardBorderWidth
    border.color: Theme.cardBorder
    clip: true

    // Keep a snapshot: live sorting can reuse the delegate while the menu is open.
    Global.Menu {
        id: actions
        property string targetName
        property var targets: []
        function show(entry, point) {
            const members = entry.members ?? [entry];
            const main = members.find(p => p.name.toLowerCase() === entry.name.toLowerCase())
                ?? members.find(p => p.pid === entry.pid);
            targetName = entry.name;
            targets = [main].concat(members.filter(p => p.pid !== main.pid)).map(p => [p.pid, p.start]);
            popup(point);
        }
        Global.MenuItem {
            text: qsTr("Open file location")
            icon.source: "../../assets/icons/folder.svg"
            onTriggered: table.processAction('reveal', JSON.stringify([actions.targets[0]]))
        }
        MenuSeparator {}
        Global.MenuItem {
            text: qsTr("End process")
            icon.source: "../../assets/icons/x.svg"
            onTriggered: confirmation.ask(false)
        }
        Global.MenuItem {
            text: qsTr("Force close")
            icon.source: "../../assets/icons/warning.svg"
            destructive: true
            onTriggered: confirmation.ask(true)
        }
    }
    Global.Dialog {
        id: confirmation
        property bool force
        function ask(immediate) {
            force = immediate;
            open();
        }
        title: force ? qsTr("Force close?") : qsTr("End process?")
        width: 400
        standardButtons: Dialog.Cancel | Dialog.Yes
        onOpened: standardButton(Dialog.Yes).text = force ? qsTr("Force close") : qsTr("End process")
        onAccepted: table.processAction(force ? 'force' : 'end', JSON.stringify(actions.targets))
        contentItem: Label {
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            text: (actions.targets.length > 1
                ? qsTr("This affects all %1 processes grouped under %2.").arg(actions.targets.length).arg(actions.targetName)
                : qsTr("%1 (PID %2)").arg(actions.targetName).arg(actions.targets[0]?.[0] ?? ''))
                + '\n\n' + (confirmation.force ? qsTr("Processes will stop immediately. Unsaved work will be lost.") : qsTr("Unsaved work may be lost."))
        }
    }

    component Tool: Global.ActionToolButton {
        id: tool
        Layout.preferredWidth: search.implicitHeight
        Layout.preferredHeight: search.implicitHeight
        padding: 0
        icon.width: 16
        icon.height: 16
        icon.color: Theme.surfaceVariantText
        background: Global.RoundedState {
            control: tool
            radius: Theme.pill(height)
            color: search.fillColor
        }
        Global.HoverTip {}
    }

    RowLayout {
        id: toolbar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12
        spacing: 8
        Label {
            text: qsTr("Processes · %1").arg(table.result.count)
            color: Theme.cardTitle
            font.pixelSize: Theme.type.titleMedium
            font.weight: Font.DemiBold
        }
        Item {
            Layout.fillWidth: true
            Layout.preferredWidth: 0
        }
        Global.CompactField {
            id: search
            Layout.preferredWidth: Math.min(240, table.width * 0.32)
            compact: true
            searchField: true
            hint: qsTr("Name or PID")
            onTextChanged: list.positionViewAtBeginning()
            Keys.onEscapePressed: clear()
        }
        Tool {
            text: table.paused ? qsTr("Resume") : qsTr("Pause")
            icon.source: "../../assets/icons/" + (table.paused ? "play-arrow" : "pause") + ".svg"
            icon.color: table.paused ? Theme.primary : Theme.surfaceVariantText
            onClicked: table.togglePause()
        }
        Tool {
            text: table.specsVisible ? qsTr("Hide system specifications") : qsTr("Show system specifications")
            icon.source: "../../assets/icons/monitor.svg"
            icon.color: table.specsVisible ? Theme.primary : Theme.surfaceVariantText
            onClicked: table.toggleSpecs()
        }
    }
    Row {
        id: tableHeader
        x: 8
        anchors.top: toolbar.bottom
        anchors.topMargin: 4
        height: 36
        Repeater {
            model: table.columns
            ItemDelegate {
                id: sort
                required property int index
                required property string modelData
                readonly property bool sorted: table.sortKey === modelData
                // The rows inset their cells by 8; the first heading covers that inset.
                width: table.sizes[index] + (index ? 0 : 8)
                height: 32
                padding: 0
                horizontalPadding: 0
                leftPadding: index ? 0 : 32
                text: table.headers[index]
                background: Global.RoundedState {
                    control: sort
                }
                contentItem: Label {
                    horizontalAlignment: sort.index ? Text.AlignHCenter : Text.AlignLeft
                    verticalAlignment: Text.AlignVCenter
                    color: sort.sorted ? Theme.primary : Theme.surfaceVariantText
                    font.pixelSize: Theme.type.labelMedium
                    font.weight: Font.DemiBold
                    text: sort.text + (sort.sorted ? (table.descending ? ' ↓' : ' ↑') : '')
                }
                onClicked: {
                    table.descending = sorted ? !table.descending : index > 1;
                    table.sortKey = modelData;
                    list.positionViewAtBeginning();
                }
            }
        }
    }
    ListView {
        id: list
        anchors.top: tableHeader.bottom
        anchors.bottom: tableFooter.top
        x: 8
        width: parent.width - 16
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: Global.ScrollThumb {}
        // Keep delegates and scroll position stable as each sample reorders processes.
        model: table.result.rows.length
        delegate: ItemDelegate {
            id: row
            required property int index
            readonly property var entry: table.result.rows[index] ?? ({})
            readonly property bool section: !!entry.count
            readonly property int groupIndex: Math.max(0, table.groups.indexOf(entry.group))
            readonly property color accent: table.groupColors[groupIndex]
            readonly property bool folded: !search.text.trim() && table.collapsed.includes(entry.group)
            readonly property bool parentRow: !!entry.size
            readonly property bool open: parentRow && (!!search.text.trim() || table.expanded.includes(entry.id))
            width: list.width
            height: section ? 36 : 32
            padding: 0
            verticalPadding: 0
            horizontalPadding: 8
            focusPolicy: section || parentRow ? Qt.StrongFocus : Qt.NoFocus
            Accessible.name: parentRow ? qsTr("%1, %2 processes, %3").arg(text).arg(entry.size).arg(open ? qsTr("expanded") : qsTr("collapsed")) : text
            text: section ? table.titles[groupIndex] : entry.name ?? ''
            background: Global.RoundedState {
                control: row
                color: row.section ? Qt.alpha(row.accent, 0.12) : 'transparent'
            }
            TapHandler {
                enabled: !row.section
                acceptedButtons: Qt.RightButton
                onTapped: event => actions.show(row.entry, row.mapToItem(table, event.position))
            }
            onClicked: {
                if (search.text.trim())
                    return;
                if (parentRow)
                    table.expanded = open ? table.expanded.filter(id => id !== entry.id) : table.expanded.concat(entry.id);
                if (!section)
                    return;
                table.collapsed = folded ? table.collapsed.filter(g => g !== entry.group) : table.collapsed.concat(entry.group);
            }
            contentItem: Item {
                RowLayout {
                    visible: row.section
                    anchors.fill: parent
                    spacing: 8
                    Impl.ColorImage {
                        visible: !search.text.trim()
                        source: "../../assets/icons/chevron-down.svg"
                        sourceSize: Qt.size(16, 16)
                        color: row.accent
                        rotation: row.folded ? -90 : 0
                        Behavior on rotation {
                            NumberAnimation {
                                duration: 400
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                    Label {
                        text: row.text
                        color: row.accent
                        font.pixelSize: Theme.type.labelLarge
                        font.weight: Font.DemiBold
                    }
                    Label {
                        text: row.entry.count ?? ''
                        color: row.accent
                        font.pixelSize: Theme.type.labelMedium
                        leftPadding: 8
                        rightPadding: 8
                        background: Rectangle {
                            radius: Theme.radius(8)
                            color: Qt.alpha(row.accent, 0.16)
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: Qt.alpha(row.accent, 0.2)
                    }
                }
                Row {
                    visible: !row.section
                    anchors.fill: parent
                    Repeater {
                        model: table.columns
                        Label {
                            id: cell
                            required property int index
                            required property string modelData
                            readonly property var value: row.entry[modelData]
                            readonly property bool percentage: modelData === 'cpu' || modelData === 'gpu'
                            readonly property real share: {
                                if (!value || index < 2)
                                    return 0;
                                if (percentage)
                                    return value / 100;
                                if (modelData === 'ram')
                                    return value / Math.max(1, table.report.totalRam);
                                return value / Math.max(1, table.report[modelData] ?? 0);
                            }
                            width: table.sizes[index]
                            height: row.height
                            leftPadding: index ? 0 : row.entry.child ? 40 : 24
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: index ? Text.AlignRight : Text.AlignLeft
                            font.pixelSize: Theme.type.labelMedium
                            color: index === 1 || value == null ? Theme.surfaceVariantText : Theme.surfaceText
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            text: index === 0 ? (row.parentRow ? value + ' (' + row.entry.size + ')' : value ?? '') : index === 1 ? (row.parentRow ? '' : value ?? '') : percentage ? Metrics.percent(value) : Metrics.bytes(value)
                            background: Rectangle {
                                radius: Theme.radius(8)
                                color: Qt.alpha(table.colors[3], Math.min(0.3, Math.sqrt(cell.share) * 0.42))
                            }
                            Impl.ColorImage {
                                visible: cell.index === 0 && row.parentRow
                                x: 4
                                anchors.verticalCenter: parent.verticalCenter
                                source: "../../assets/icons/chevron-down.svg"
                                sourceSize: Qt.size(16, 16)
                                color: Theme.surfaceVariantText
                                rotation: row.open ? 0 : -90
                                Behavior on rotation {
                                    NumberAnimation {
                                        duration: 400
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        Label {
            anchors.centerIn: parent
            visible: !list.count
            text: table.report.processes ? qsTr("No matching processes") : qsTr("Reading processes…")
            color: Theme.surfaceVariantText
        }
    }
    RowLayout {
        id: tableFooter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        height: 40
        spacing: 8
        Rectangle {
            implicitHeight: 8
            implicitWidth: 8
            radius: 4
            color: table.paused ? Theme.hueColor(0.11) : Theme.hueColor(0.41)
        }
        Label {
            text: table.paused ? qsTr("Paused") : qsTr("Live · 1 s refresh")
            font.pixelSize: Theme.type.labelMedium
            color: Theme.surfaceVariantText
        }
        Item {
            Layout.fillWidth: true
        }
        Label {
            readonly property int minutes: Math.floor((table.report.uptime ?? 0) / 60)
            text: qsTr("Uptime  %1d %2h %3m").arg(Math.floor(minutes / 1440)).arg(Math.floor(minutes / 60) % 24).arg(minutes % 60)
            font.pixelSize: Theme.type.labelMedium
            color: Theme.surfaceVariantText
        }
    }
}
