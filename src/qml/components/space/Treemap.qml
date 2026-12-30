pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../composables"
import "../global" as Global
import "../../utils/Space.js" as Space

ColumnLayout {
    id: map
    required property var items
    required property string selected
    required property string hovered
    required property string emptyText
    property int gap: 4
    property bool legend: true
    signal hover(string url)
    signal toggle(string url)

    // ponytail: 120 tiles, the rest merged into one; raise if small files need to be visible.
    readonly property var tiles: Space.tiles(items, 120)
    // False while a neighbour slides: cards stretch, then glide once into the new arrangement.
    property bool settled: true
    property size frame: Qt.size(0, 0)
    readonly property var rects: Space.layout(tiles, frame.width, frame.height)
    readonly property real stretchX: frame.width > 0 ? canvas.width / frame.width : 1
    readonly property real stretchY: frame.height > 0 ? canvas.height / frame.height : 1
    function fit() {
        if (settled)
            frame = Qt.size(canvas.width, canvas.height);
    }
    onSettledChanged: {
        if (settled)
            glide.restart();
        fit();
    }
    component Glide: NumberAnimation {
        duration: 400
        easing.type: Easing.InOutCubic
    }
    readonly property real total: tiles.reduce((sum, t) => sum + t.size, 0)
    property var pointed: null
    spacing: 8

    function tint(tile) {
        return Theme.chartColors[tile.rank % Theme.chartColors.length];
    }
    function title(tile) {
        return tile.url ? tile.name : qsTr("%1 more items").arg(tile.rest);
    }
    function bytes(size) {
        return Qt.locale().formattedDataSize(size, 1, Locale.DataSizeTraditionalFormat);
    }
    function point(tile) {
        pointed = tile;
        hover(tile ? tile.url : "");
    }
    onTilesChanged: point(null)

    Item {
        id: canvas
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        clip: true
        onWidthChanged: map.fit()
        onHeightChanged: map.fit()
        Timer {
            id: glide
            interval: 400
        }
        HoverHandler {
            id: cursor
        }
        Label {
            anchors.centerIn: parent
            visible: !map.tiles.length
            text: map.emptyText
            color: Theme.surfaceVariantText
            font.pixelSize: Theme.type.labelLarge
        }
        Repeater {
            model: map.tiles
            TreemapCard {
                id: tile
                required property var modelData
                required property int index
                readonly property var rect: map.rects[index] ?? ({ x: 0, y: 0, w: 0, h: 0 })
                x: rect.x * map.stretchX + map.gap / 2
                y: rect.y * map.stretchY + map.gap / 2
                width: Math.max(1, rect.w * map.stretchX - map.gap)
                height: Math.max(1, rect.h * map.stretchY - map.gap)
                Behavior on x {
                    enabled: glide.running
                    Glide {}
                }
                Behavior on y {
                    enabled: glide.running
                    Glide {}
                }
                Behavior on width {
                    enabled: glide.running
                    Glide {}
                }
                Behavior on height {
                    enabled: glide.running
                    Glide {}
                }
                tint: map.tint(modelData)
                title: map.title(modelData)
                bytes: map.bytes(modelData.size)
                symbol: "../../assets/icons/" + (!modelData.url ? "layers" : modelData.dir ? "folder" : "file") + ".svg"
                interactive: !!modelData.url
                active: interactive && (map.hovered === modelData.url || map.selected === modelData.url)
                onHoveredChanged: {
                    if (hovered)
                        map.point(modelData);
                    else if (map.pointed === modelData)
                        map.point(null);
                }
                onTapped: map.toggle(modelData.url)
            }
        }
        Global.HoverTip {
            visible: cursor.hovered && !!map.pointed
            x: Math.max(0, Math.min(cursor.point.position.x + 16, canvas.width - width))
            y: Math.max(0, cursor.point.position.y - height - 12)
            width: Math.min(implicitWidth, 264)
            text: map.pointed ? qsTr("%1\nSize: %2\nProportion: %3%").arg(map.title(map.pointed)).arg(map.bytes(map.pointed.size)).arg((map.pointed.size / map.total * 100).toFixed(2)) : ""
        }
    }

    Flickable {
        id: keys
        Layout.fillWidth: true
        Layout.preferredHeight: map.legend && map.height >= 160 ? Math.min(80, map.height / 4, flow.implicitHeight) : 0
        visible: Layout.preferredHeight > 0
        opacity: map.legend ? 1 : 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentHeight: flow.implicitHeight
        ScrollBar.vertical: Global.ScrollThumb {}
        Behavior on Layout.preferredHeight {
            NumberAnimation {
                duration: 400
                easing.type: Easing.InOutCubic
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: 400
            }
        }
        Flow {
            id: flow
            width: keys.width - 12
            spacing: 4
            Repeater {
                model: map.tiles
                ItemDelegate {
                    id: key
                    required property var modelData
                    height: 24
                    horizontalPadding: 8
                    verticalPadding: 0
                    hoverEnabled: true
                    highlighted: !!modelData.url && (map.hovered === modelData.url || map.selected === modelData.url)
                    Accessible.name: map.title(modelData)
                    background: Global.RoundedState {
                        control: key
                        color: key.highlighted ? Theme.secondaryContainer : "transparent"
                    }
                    contentItem: Row {
                        spacing: 4
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 8
                            height: 8
                            radius: 2
                            color: map.tint(key.modelData)
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, 128)
                            text: map.title(key.modelData)
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.pixelSize: Theme.type.labelMedium
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: map.bytes(key.modelData.size)
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.type.labelMedium
                        }
                    }
                    onHoveredChanged: map.hover(hovered ? modelData.url : "")
                    onClicked: if (modelData.url)
                        map.toggle(modelData.url)
                }
            }
        }
    }
}
