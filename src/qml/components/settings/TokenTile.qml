pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../../utils/Palettes.js" as Palettes

Pane {
    id: tile
    required property var token
    property bool editable: false
    signal clicked
    activeFocusOnTab: editable
    Accessible.role: editable ? Accessible.Button : Accessible.Pane
    Accessible.name: token.name + " " + token.hex
    Accessible.onPressAction: if (editable)
        clicked()
    Keys.onReturnPressed: if (editable)
        clicked()
    Keys.onSpacePressed: if (editable)
        clicked()
    TapHandler {
        enabled: tile.editable
        onTapped: tile.clicked()
    }
    readonly property color ink: Palettes.contrast(token.hex)
    padding: 0
    // Pane cannot draw an outline.
    background: Rectangle {
        radius: Theme.radius(12)
        color: Theme.surfaceContainer
        border.width: Theme.lineWidth
        border.color: tile.activeFocus ? Theme.primary : hover.hovered ? Theme.outline : Theme.lineColor
        Behavior on border.color {
            ColorAnimation {
                duration: 400
            }
        }
    }
    HoverHandler {
        id: hover
        cursorShape: tile.editable ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
    contentItem: ColumnLayout {
        spacing: 0
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 56
            Layout.margins: 1
            topLeftRadius: Math.max(0, Theme.radius(12) - 1)
            topRightRadius: Math.max(0, Theme.radius(12) - 1)
            color: tile.token.hex
            Label {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 8
                text: "Aa"
                font.pixelSize: Theme.type.labelLarge
                font.weight: Font.DemiBold
                color: tile.ink
            }
        }
        ColumnLayout {
            Layout.margins: 8
            spacing: 4
            Label {
                Layout.fillWidth: true
                text: tile.token.name
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 2
                elide: Text.ElideRight
                font.pixelSize: Theme.type.labelMedium
                font.weight: Font.DemiBold
            }
            Label {
                text: tile.token.hex.toUpperCase()
                font.pixelSize: Theme.type.bodySmall
                font.family: "monospace"
                color: Theme.surfaceVariantText
            }
            Item {
                Layout.fillHeight: true
            }
            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: tile.token.role
                elide: Text.ElideRight
                font.pixelSize: Theme.type.labelMedium
                color: Theme.primary
            }
        }
    }
}
