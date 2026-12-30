pragma ComponentBehavior: Bound
import QtQuick
import "../global" as Global
import QtQuick.Controls
import QtQuick.Controls.Material
import "../../composables"

Global.CardPane {
    id: panel
    required property ScannedFiles preview
    padding: 12
    Material.background: Theme.panel
    Material.roundedScale: Material.ExtraLargeScale
    Material.elevation: 0

    contentItem: Flickable {
        id: viewport
        implicitHeight: chips.implicitHeight
        contentHeight: chips.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ScrollBar.vertical: Global.ScrollThumb {}

        Flow {
            id: chips
            width: viewport.width
            spacing: 8
            Repeater {
                model: panel.preview.extensions
                delegate: Global.Button {
                    required property var modelData
                    readonly property var entries: modelData.entries
                    checked: panel.preview.count(entries) === entries.length
                    text: "%1 [%2]".arg(modelData.ext ? "." + modelData.ext : qsTr("No extension")).arg(entries.length)
                    height: 32
                    topInset: 0
                    bottomInset: 0
                    verticalPadding: 0
                    leftPadding: 12
                    rightPadding: 12
                    spacing: 8
                    font.family: "monospace"
                    font.pixelSize: Theme.type.labelMedium
                    icon.source: "../../assets/icons/square-check.svg"
                    icon.width: 16
                    icon.height: 16
                    icon.color: Material.foreground
                    Material.accent: Theme.primaryText
                    Material.background: checked ? Theme.primaryFill : Theme.surfaceContainerHigh
                    Material.foreground: checked ? Theme.primaryText : Theme.surfaceText
                    Material.roundedScale: Theme.radius(Material.SmallScale)
                    Material.elevation: 0
                    background.layer.enabled: false
                    onClicked: panel.preview.toggle(entries)
                }
            }
            Label {
                visible: !panel.preview.extensions.length
                width: chips.width
                text: qsTr("No files to show. Select or drop a folder to view file extensions.")
                wrapMode: Text.WordWrap
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.type.bodySmall
            }
        }
    }
}
