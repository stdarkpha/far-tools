pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import QtQuick.Layouts
import "../../composables"
import "../../utils"
import "." as Global

Global.Button {
    id: card
    required property bool animateSelection
    required property string description
    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.preferredWidth: 0
    checkable: true
    autoExclusive: true
    property real selection: checked ? 1 : 0
    Behavior on selection {
        enabled: card.animateSelection
        NumberAnimation { duration: 400; easing.type: Easing.InOutCubic }
    }
    padding: 16
    topInset: 0; bottomInset: 0
    Accessible.description: description
    // Material buttons do not expose a persistent selection outline.
    background: Rectangle {
        radius: Theme.radius(16)
        border.width: card.visualFocus ? 2 : Theme.lineWidth
        border.color: card.visualFocus ? Theme.primary : Theme.lineColor
        color: Theme.cardFill(Utils.alpha(Theme.surfaceText, card.hovered ? 0.08 * (1 - card.selection) : 0))
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            border.width: 2
            border.color: Theme.primary
            color: Utils.alpha(Theme.primary, 0.1)
            opacity: card.selection
        }
    }
    contentItem: ColumnLayout {
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Impl.ColorImage {
                source: card.icon.source
                sourceSize: Qt.size(24, 24)
                color: Theme.primary
            }
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                text: qsTr("Selected")
                opacity: card.selection
                Accessible.ignored: !card.checked
                font.pixelSize: Theme.type.labelMedium
                color: Theme.primary
            }
        }
        Label {
            Layout.fillWidth: true
            text: card.text
            color: Theme.cardTitle
            font.pixelSize: Theme.type.labelLarge
            font.weight: Font.DemiBold
            wrapMode: Text.WordWrap
        }
        Label {
            Layout.fillWidth: true
            Layout.fillHeight: true
            text: card.description
            font.pixelSize: Theme.type.bodySmall
            color: Theme.surfaceVariantText
            wrapMode: Text.WordWrap
        }
    }
}
