pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import fartools
import "../../composables"
import "../global" as Global

ListView {
    id: files
    required property var groupData
    required property var selection
    required property bool lastCopy
    signal toggle(var file)
    model: groupData.files
    implicitHeight: Math.min(6, count) * 56
    interactive: count > 6
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: Global.ScrollThumb {}
    delegate: ItemDelegate {
        id: row
        required property var modelData
        readonly property bool chosen: files.selection.has(modelData.url)
        readonly property bool locked: !chosen && files.lastCopy
        width: files.width - 8
        height: 56
        horizontalPadding: 8
        verticalPadding: 4
        onClicked: if (!locked) files.toggle(modelData)
        background: Global.RoundedState {
            control: row
            border.width: 1
            border.color: row.chosen ? Theme.primary : Qt.alpha(Theme.primary, 0.08)
            color: row.chosen ? Qt.tint(Theme.surfaceContainer, Qt.alpha(Theme.primary, 0.14)) : Theme.surfaceContainer
        }
        contentItem: RowLayout {
            spacing: 8
            Global.SelectBox {
                checked: row.chosen
                enabled: !row.locked
                Accessible.name: row.modelData.name
                onClicked: files.toggle(row.modelData)
            }
            Global.FileIcon {
                Layout.preferredWidth: 32; Layout.preferredHeight: 32
                ext: row.modelData.ext
                icon: ext ? '' : '../../assets/icons/file.svg'
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Label {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: row.modelData.name
                    font.pixelSize: Theme.type.labelLarge
                    elide: Text.ElideMiddle
                }
                Label {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: Neat.displayPath(row.modelData.url)
                    font.pixelSize: Theme.type.labelMedium
                    color: Theme.surfaceVariantText
                    elide: Text.ElideMiddle
                    Global.HoverTip { visible: row.hovered; text: Neat.displayPath(row.modelData.url); delay: 600 }
                }
            }
            Label {
                visible: files.width > 560
                text: Qt.formatDateTime(new Date(row.modelData.mtime), 'd MMM yyyy HH:mm')
                font.pixelSize: Theme.type.labelMedium
                color: Theme.surfaceVariantText
            }
            Label {
                color: Theme.tertiary
                text: Qt.locale().formattedDataSize(row.modelData.size)
                font.pixelSize: Theme.type.labelMedium
            }
            Global.ActionToolButton {
                Layout.preferredWidth: 32; Layout.preferredHeight: 32
                icon.color: Theme.primary
                text: qsTr('Show in folder')
                icon.source: '../../assets/icons/folder-search.svg'
                icon.width: 16; icon.height: 16
                onClicked: FileTools.reveal(row.modelData.url)
                Global.HoverTip {}
            }
        }
    }
}
