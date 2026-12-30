pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import QtQuick.Layouts
import "../../composables"
import "../../utils"
import "../global" as Global

Item {
    id: view
    required property var rows
    required property var selected
    property var cutPaths: new Set()
    required property bool gridMode
    required property int sortIndex
    required property string emptyText
    signal selectEntry(var entry, bool toggle, bool range)
    signal selectBox(var paths)
    signal moveRequested(var paths, var target)
    readonly property bool dragging: drag.dragging
    signal selectAll
    signal clearSelection
    signal openEntry(var entry)
    signal contextMenu(var entry)
    signal blankContextMenu
    TapHandler {
        parent: drag.surface
        acceptedButtons: Qt.RightButton
        onTapped: point => {
            const surface = drag.surface
            if (surface.indexAt(point.position.x + surface.contentX, point.position.y + surface.contentY) < 0)
                view.blankContextMenu();
        }
    }
    signal sort(int index)
    onRowsChanged: {
        if (drag.dragging)
            drag.finish(false);
        table.page = 0;
        grid.positionViewAtBeginning();
    }

    component Caption: Label {
        font.pixelSize: Theme.type.labelMedium
        color: Theme.surfaceVariantText
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    component Symbol: Loader {
        id: symbol
        required property var entry
        required property bool activeHover
        property bool showCaption: false
        readonly property string ext: entry.name.lastIndexOf('.') > 0 ? entry.name.split('.').pop().toLowerCase() : ''
        readonly property bool isImage: !entry.dir && ['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp', 'svg', 'avif', 'ico'].includes(ext) && entry.urls && entry.urls.length > 0
        sourceComponent: entry.dir ? folder : isImage ? thumb : file
        Component {
            id: folder
            ExplorerFolder {
                activeHover: symbol.activeHover
                paperCount: symbol.entry.papers ?? 3
                caption: symbol.showCaption ? symbol.entry.name : ""
            }
        }
        Component {
            id: thumb
            Item {
                Global.FileIcon {
                    anchors.fill: parent
                    visible: preview.status !== Image.Ready
                    color: Theme.tertiary
                    ext: symbol.ext
                    icon: ext ? '' : '../../assets/icons/file.svg'
                }
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radius(8)
                    color: 'transparent'
                    clip: true
                    visible: preview.status === Image.Ready
                    Image {
                        id: preview
                        anchors.fill: parent
                        source: symbol.entry.urls[0]
                        asynchronous: true
                        cache: true
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(384, 384)
                    }
                }
            }
        }
        Component {
            id: file
            Global.FileIcon {
                color: Theme.tertiary
                ext: symbol.ext
                icon: ext ? '' : '../../assets/icons/file.svg'
            }
        }
    }
    component Entry: ItemDelegate {
        id: entry
        required property var modelData
        readonly property bool chosen: view.selected.has(modelData.path)
        readonly property bool receiving: drag.targetFolder?.path === modelData.path
        opacity: drag.moving.has(modelData.path) ? 0 : view.cutPaths.has(modelData.path) ? 0.65 : 1
        text: modelData.name
        padding: 8
        hoverEnabled: true
        down: pointer.pressed || pressed
        Global.PressFeedback {
            control: entry
            pressed: entry.down
            pressedScale: 0.95
        }
        background: Global.RoundedState {
            control: entry
            border.width: entry.receiving ? 2 : 0
            border.color: Theme.primary
            color: entry.receiving ? Theme.primaryContainer : entry.chosen ? Theme.secondaryContainer : 'transparent'
            Behavior on color {
                ColorAnimation {
                    duration: 160
                }
            }
        }
        Global.HoverTip {
            visible: !drag.dragging && entry.hovered
            delay: 600
            text: entry.text + '\n' + qsTr('%1 linked locations').arg(entry.modelData.urls.length)
        }
        MouseArea {
            id: pointer
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                entry.forceActiveFocus();
                if (mouse.button === Qt.RightButton) {
                    if (!entry.chosen)
                        view.selectEntry(entry.modelData, false, false);
                    view.contextMenu(entry.modelData);
                } else {
                    view.selectEntry(entry.modelData, !!(mouse.modifiers & (Qt.ControlModifier | Qt.MetaModifier)), !!(mouse.modifiers & Qt.ShiftModifier));
                }
            }
            onDoubleClicked: mouse => {
                if (mouse.button === Qt.LeftButton)
                    view.openEntry(entry.modelData);
            }
        }
        onClicked: view.selectEntry(modelData, false, false)
        Keys.onReturnPressed: view.openEntry(modelData)
    }
    Global.CardPane {
        anchors.fill: parent
        visible: view.gridMode
        padding: 8
        Material.roundedScale: Material.LargeScale
        Material.background: Theme.panel
        Material.elevation: 0
        GridView {
            id: grid
            acceptedButtons: Qt.NoButton
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: gridFooter.top
            readonly property int tileSize: Math.round(zoom.value)
            readonly property int columns: Math.max(1, Math.floor(width / (tileSize + 24)))
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: width / columns
            cellHeight: tileSize + 24
            model: visible ? view.rows : []
            ScrollBar.vertical: Global.ScrollThumb {}
            TapHandler {
                onTapped: point => {
                    if (grid.indexAt(point.position.x + grid.contentX, point.position.y + grid.contentY) < 0)
                        view.clearSelection();
                }
            }
            delegate: Entry {
                id: tile
                width: grid.cellWidth - 4
                height: grid.cellHeight - 4
                readonly property bool insetName: modelData.dir && grid.tileSize >= 112
                contentItem: ColumnLayout {
                    spacing: 4
                    Symbol {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: tile.insetName ? grid.tileSize : grid.tileSize - 44
                        Layout.preferredHeight: Layout.preferredWidth
                        showCaption: tile.insetName
                        entry: tile.modelData
                        activeHover: tile.hovered || tile.receiving
                    }
                    Caption {
                        visible: !tile.insetName
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        color: tile.chosen ? Theme.secondaryContainerText : Theme.surfaceText
                        text: tile.text
                        elide: Text.ElideMiddle
                    }
                    Caption {
                        Layout.alignment: Qt.AlignHCenter
                        visible: !tile.insetName
                        text: tile.modelData.dir ? qsTr('Folder') : Qt.locale().formattedDataSize(tile.modelData.size)
                    }
                }
            }
        }
        Caption {
            anchors.centerIn: grid
            visible: !view.rows.length
            text: view.emptyText
        }
        RowLayout {
            id: gridFooter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            height: 44
            spacing: 12
            Caption {
                Layout.fillWidth: true
                text: qsTr('%1 items').arg(Utils.compactCount(view.rows.length))
            }
            Impl.ColorImage {
                source: '../../assets/icons/items-grid-small-16.svg'
                sourceSize: Qt.size(14, 14)
                color: Theme.surfaceVariantText
            }
            Slider {
                id: zoom
                Layout.preferredWidth: 112
                from: 80
                to: 192
                stepSize: 8
                snapMode: Slider.SnapOnRelease
                value: 128
                Accessible.name: qsTr('Grid size')
            }
            Impl.ColorImage {
                source: '../../assets/icons/items-grid-small-16.svg'
                sourceSize: Qt.size(22, 22)
                color: Theme.surfaceVariantText
            }
        }
        Item {
            anchors.fill: parent
            WheelHandler {
                acceptedModifiers: Qt.ControlModifier
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                enabled: view.gridMode && !view.dragging
                onWheel: event => {
                    const delta = event.angleDelta.y || event.pixelDelta.y;
                    if (!delta)
                        return;
                    zoom.value = Math.max(zoom.from, Math.min(zoom.to, zoom.value + zoom.stepSize * delta / 120));
                    event.accepted = true;
                }
            }
        }
    }
    component Heading: Label {
        font.pixelSize: Theme.type.labelLarge
        font.weight: Font.DemiBold
        color: Theme.surfaceText
        elide: Text.ElideRight
    }
    component SortHeading: Item {
        id: cell
        required property int order
        property alias text: heading.text
        readonly property bool active: (view.sortIndex & ~1) === order
        readonly property bool descending: view.sortIndex % 2 === 1
        readonly property int labelWidth: Math.ceil(title.implicitWidth) + labels.spacing + heading.leftPadding + heading.rightPadding
        implicitWidth: labelWidth + Math.ceil(arrows.advanceWidth)
        Layout.minimumWidth: implicitWidth
        implicitHeight: 36
        TextMetrics {
            id: arrows
            font: arrow.font
            text: "↑↓"
        }
        Global.Button {
            id: heading
            width: cell.labelWidth + Math.ceil(arrow.implicitWidth)
            height: cell.height
            leftPadding: 8
            rightPadding: 8
            verticalPadding: 0
            topInset: 0
            bottomInset: 0
            hoverEnabled: true
            Accessible.description: !cell.active ? qsTr("Sort column") : cell.descending ? qsTr("Descending") : qsTr("Ascending")
            onClicked: view.sort(cell.active ? view.sortIndex ^ 1 : cell.order)
            background: Global.RoundedState {
                control: heading
            }
            contentItem: RowLayout {
                id: labels
                spacing: 4
                Heading {
                    id: title
                    text: heading.text
                    Layout.minimumWidth: Math.ceil(implicitWidth)
                }
                Heading {
                    id: arrow
                    text: !cell.active ? "↑↓" : cell.descending ? "↓" : "↑"
                    color: cell.active ? Theme.primary : Theme.surfaceVariantText
                }
            }
        }
    }
    Global.ResultTable {
        id: table
        anchors.fill: parent
        visible: !view.gridMode
        rows: visible ? view.rows : []
        pageSizes: [50, 100, 200]
        minimumContentWidth: 440
        emptyText: view.emptyText
        totalText: qsTr('%1 selected').arg(Utils.compactCount(view.selected.size))
        onBlankClicked: view.clearSelection()
        heading: Item {
            implicitHeight: 48
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 12
                Global.SelectBox {
                    enabled: view.rows.length > 0
                    checkState: !view.selected.size ? Qt.Unchecked : view.selected.size === view.rows.length ? Qt.Checked : Qt.PartiallyChecked
                    onClicked: view.selected.size === view.rows.length ? view.clearSelection() : view.selectAll()
                }
                SortHeading {
                    Layout.fillWidth: true
                    text: qsTr('Name')
                    order: 0
                }
                SortHeading {
                    Layout.preferredWidth: 96
                    text: qsTr('Size')
                    order: 2
                }
                SortHeading {
                    Layout.preferredWidth: 152
                    text: qsTr('Modified')
                    order: 4
                }
            }
        }
        rowDelegate: Entry {
            id: row
            width: ListView.view.width
            height: 48
            contentItem: RowLayout {
                z: 1
                spacing: 8
                Global.SelectBox {
                    checked: row.chosen
                    onClicked: view.selectEntry(row.modelData, true, false)
                }
                Symbol {
                    entry: row.modelData
                    activeHover: row.hovered || row.receiving
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                }
                Caption {
                    Layout.fillWidth: true
                    text: row.text
                    elide: Text.ElideMiddle
                    color: row.chosen ? Theme.secondaryContainerText : Theme.surfaceText
                }
                Caption {
                    Layout.preferredWidth: 96
                    text: row.modelData.dir ? qsTr('Folder') : Qt.locale().formattedDataSize(row.modelData.size)
                }
                Caption {
                    Layout.preferredWidth: 152
                    text: Qt.formatDateTime(new Date(row.modelData.mtime), 'd MMM yyyy HH:mm')
                }
            }
        }
    }
    ExplorerDrag {
        id: drag
        anchors.fill: parent
        clip: true
        surface: view.gridMode ? grid : table.listView
        entries: view.gridMode ? view.rows : table.entries
        selected: view.selected
        columns: view.gridMode ? grid.columns : 1
        cellWidth: view.gridMode ? grid.cellWidth : table.listView.width
        cellHeight: view.gridMode ? grid.cellHeight : 48
        onSelectBox: paths => view.selectBox(paths)
        onMoveRequested: (paths, target) => view.moveRequested(paths, target)
    }
}
