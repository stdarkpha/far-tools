import QtQuick
import "../../composables"
import "../../utils"

// Stock separators draw a full line, not a centered elastic grip.
Rectangle {
    required property real containerHeight
    required property bool active
    readonly property real minimumLength: Math.max(32, containerHeight * 0.10)
    // Animate only hover progress so resizing the container tracks immediately.
    property real progress: 1
    property real startStretch: 0
    property real targetStretch: 0
    readonly property real stretch: startStretch + (targetStretch - startStretch) * Utils.easeOutElastic(progress)
    implicitWidth: 4
    implicitHeight: Math.min(containerHeight, minimumLength * Math.max(1, 1.2 + 0.5 * stretch))
    radius: width / 2
    color: active ? Theme.primary : Theme.outline

    onActiveChanged: {
        // Reverse from the current visual length, even mid-overshoot.
        const current = stretch
        animation.stop()
        startStretch = current
        targetStretch = active ? 1 : 0
        animation.start()
    }

    NumberAnimation on progress {
        id: animation
        running: false
        from: 0
        to: 1
        duration: 1200
        easing.type: Easing.Linear
    }
}
