import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material


// Keep a wider drag target than the visible divider on transparent surfaces.
Pane {
    id: handle
    property real reveal: 1
    implicitWidth: (grip.implicitWidth + leftPadding + rightPadding) * reveal
    // SplitView sets an explicit handle width at creation, so implicitWidth alone will not track reveal.
    Binding on width { value: handle.implicitWidth }
    opacity: reveal
    enabled: reveal === 1
    horizontalPadding: 8
    verticalPadding: 0
    Material.background: "transparent"
    readonly property bool active: hover.hovered || SplitHandle.pressed
    HoverHandler {
        id: hover
        cursorShape: Qt.SplitHCursor
    }

    // Animate only the visible grip, keeping the SplitView hit area stable.
    SeparatorGrip {
        id: grip
        anchors.centerIn: parent
        containerHeight: handle.height
        active: handle.active
    }
}
