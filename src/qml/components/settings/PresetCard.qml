pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

ItemDelegate {
    id: card
    required property var preset
    property bool active: false
    text: preset.name
    padding: 12
    hoverEnabled: true
    Accessible.description: preset.description
    Accessible.selected: active
    Global.PressFeedback {
        control: card
        pressedScale: 0.97
    }
    background: Global.RoundedState {
        control: card
        border.width: card.active || card.visualFocus ? 2 : Theme.lineWidth
        border.color: card.active || card.visualFocus ? Theme.primary : Theme.lineColor
        color: Theme.cardFill(Qt.alpha(Theme.primary, card.active ? 0.1 : 0))
        Behavior on color {
            ColorAnimation {
                duration: 400
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: 400
            }
        }
    }
    contentItem: ColumnLayout {
        spacing: 8
        RowLayout {
            Label {
                Layout.fillWidth: true
                text: card.text
                elide: Text.ElideRight
                color: Theme.cardTitle
                font.pixelSize: Theme.type.labelLarge
                font.weight: Font.DemiBold
            }
            Badge {
                text: qsTr("Active")
                tint: Theme.primary
                opacity: card.active ? 1 : 0
                Accessible.ignored: !card.active
                Behavior on opacity {
                    NumberAnimation {
                        duration: 400
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
        Label {
            Layout.fillWidth: true
            text: card.preset.description
            elide: Text.ElideRight
            font.pixelSize: Theme.type.bodySmall
            color: Theme.surfaceVariantText
        }
        RowLayout {
            spacing: 4
            Repeater {
                model: ["surface", "surface_container_high", "primary", "secondary", "tertiary", "on_surface"]
                Rectangle {
                    required property string modelData
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    radius: 10
                    color: card.preset.tokens[modelData] ?? "transparent"
                    border.width: 1
                    border.color: Theme.outlineVariant
                }
            }
        }
    }
}
