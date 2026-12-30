import QtQuick
import QtQuick.Templates as T
import "../../composables"

// Keep the pointer target stable while the visible thumb expands inward.
T.ScrollBar {
    id: bar
    implicitWidth: 12
    implicitHeight: 12
    hoverEnabled: true
    visible: policy === T.ScrollBar.AlwaysOn || (policy === T.ScrollBar.AsNeeded && size < 1)
    minimumSize: Math.min(1, 24 / Math.max(1, vertical ? height : width))

    HoverHandler {
        id: containerHover
        parent: bar.parent
        blocking: false
    }

    contentItem: Item {
        property real reveal: containerHover.hovered || bar.hovered ? 1 : 0
        opacity: bar.pressed || bar.policy === T.ScrollBar.AlwaysOn ? 1 : reveal
        Behavior on reveal {
            NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
        }
        Rectangle {
            property real thickness: bar.hovered || bar.pressed ? 8 : 4
            width: bar.vertical ? thickness : parent.width
            height: bar.vertical ? parent.height : thickness
            x: bar.vertical ? (bar.mirrored ? 2 : parent.width - width - 2) : 0
            y: bar.vertical ? 0 : parent.height - height - 2
            radius: thickness / 2
            property real idleOpacity: bar.hovered ? 0.52 : 0.24
            color: bar.pressed ? Theme.primary : Theme.surfaceText
            opacity: bar.pressed ? 1 : idleOpacity
            Behavior on thickness {
                NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
            }
            Behavior on idleOpacity {
                NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
            }
        }
    }
}
