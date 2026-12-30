pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import fartools
import "../../composables"
import "../global" as Global

GridView {
    id: photos
    required property var groupData
    required property var selection
    required property bool lastCopy
    signal toggle(var file)
    readonly property int columns: Math.max(1, Math.min(5, Math.floor(width / 184)))
    readonly property int lines: Math.ceil(count / columns)
    cellWidth: width / columns
    cellHeight: 248
    implicitHeight: Math.min(lines, 2) * cellHeight
    model: groupData.files
    interactive: lines > 2
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    ScrollBar.vertical: Global.ScrollThumb {}
    delegate: ItemDelegate {
        id: tile
        required property var modelData
        readonly property bool chosen: photos.selection.has(modelData.url)
        readonly property bool locked: !chosen && photos.lastCopy
        width: photos.cellWidth - 8
        height: photos.cellHeight - 8
        padding: 8
        hoverEnabled: true
        onClicked: if (!locked)
            photos.toggle(modelData)
        Global.PressFeedback {
            control: tile
            pressedScale: 0.98
        }
        background: Global.RoundedState {
            control: tile
            border.width: 1
            border.color: tile.chosen ? Theme.primary : Qt.alpha(Theme.primary, 0.08)
            color: tile.chosen ? Qt.tint(Theme.surfaceContainer, Qt.alpha(Theme.primary, 0.14)) : Theme.surfaceContainer
        }
        contentItem: ColumnLayout {
            spacing: 4
            RowLayout {
                Global.SelectBox {
                    checked: tile.chosen
                    enabled: !tile.locked
                    Accessible.name: tile.modelData.name
                    onClicked: photos.toggle(tile.modelData)
                }
                Label {
                    Layout.fillWidth: true
                    text: qsTr('Distance %1').arg(tile.modelData.distance)
                    color: Theme.primary
                    font.pixelSize: Theme.type.labelMedium
                    elide: Text.ElideRight
                }
                Global.ActionToolButton {
                    id: reveal
                    padding: 0
                    background: Global.RoundedState {
                        control: reveal
                        radius: Theme.pill(height)
                    }
                    opacity: tile.hovered || hovered || visualFocus || tile.visualFocus ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 200
                        }
                    }
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    icon.color: Theme.primary
                    text: qsTr('Show in folder')
                    icon.source: '../../assets/icons/folder-search.svg'
                    icon.width: 16
                    icon.height: 16
                    onClicked: FileTools.reveal(tile.modelData.url)
                    Global.HoverTip {}
                }
            }
            Image {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                Layout.minimumWidth: 0
                source: tile.modelData.url
                asynchronous: true
                sourceSize: Qt.size(448, 320)
                fillMode: Image.PreserveAspectFit
                Global.FileIcon {
                    anchors.centerIn: parent
                    visible: parent.status !== Image.Ready
                    ext: tile.modelData.ext
                }
            }
            Label {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                font.weight: Font.DemiBold
                text: tile.modelData.name
                font.pixelSize: Theme.type.labelLarge
                elide: Text.ElideMiddle
                Global.HoverTip {
                    visible: tile.hovered
                    delay: 600
                    text: Neat.displayPath(tile.modelData.url)
                }
            }
            Label {
                Layout.fillWidth: true
                text: tile.modelData.width + ' × ' + tile.modelData.height + '  ·  ' + Qt.locale().formattedDataSize(tile.modelData.size)
                color: Theme.tertiary
                font.pixelSize: Theme.type.labelMedium
                elide: Text.ElideRight
            }
            Label {
                Layout.fillWidth: true
                text: Qt.formatDate(new Date(tile.modelData.mtime), 'dd MMM yyyy')
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.type.labelMedium
                elide: Text.ElideRight
            }
        }
    }
}
