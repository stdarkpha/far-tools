import QtQuick
import QtQuick.Controls as Controls
import "../../composables"
import "../space" as Space

// Stock slider behaviour with Space's Share bar as the track.
Controls.Slider {
    id: slider
    property color tint: Theme.primary
    padding: 0
    implicitWidth: 200
    implicitHeight: 32
    hoverEnabled: true
    background: Space.ShareBar {
        y: (slider.height - height) / 2
        width: slider.width
        height: 20
        value: slider.position
        tint: slider.enabled ? slider.tint : Theme.disabledText
        Accessible.ignored: true
        Behavior on value {
            NumberAnimation {
                duration: 120
                easing.type: Easing.OutCubic
            }
        }
        Behavior on tint {
            ColorAnimation {
                duration: 400
            }
        }
    }
    // ShareBar draws the knob; its 6px width must match for the pointer to line up.
    handle: Item {
        x: slider.visualPosition * (slider.width - width)
        y: (slider.height - height) / 2
        width: 6
        height: 20
        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: width / 2
            color: Qt.alpha(slider.tint, 0.16)
            border.width: slider.visualFocus ? 2 : 0
            border.color: slider.tint
            opacity: slider.visualFocus || slider.pressed || slider.hovered ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: 400
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
