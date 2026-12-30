import QtQuick
import QtQuick.Templates as T

// Animate the visuals, not the control's hit area.
StateGroup {
    id: feedback
    required property T.AbstractButton control
    property bool pressed: control.pressed
    property real pressedScale: 0.78
    property real factor: 1
    readonly property Binding contentScale: Binding {
        target: feedback.control.contentItem
        property: "scale"
        value: feedback.factor
    }
    readonly property Binding backgroundScale: Binding {
        target: feedback.control.background
        property: "scale"
        value: feedback.factor
    }
    states: State {
        name: "pressed"
        when: feedback.pressed
        PropertyChanges { feedback.factor: feedback.pressedScale }
    }
    transitions: [
        Transition {
            to: "pressed"
            NumberAnimation { property: "factor"; duration: 90; easing.type: Easing.OutQuad }
        },
        Transition {
            from: "pressed"
            NumberAnimation { property: "factor"; duration: 400; easing.type: Easing.OutElastic; easing.period: 0.4 }
        }
    ]
}
