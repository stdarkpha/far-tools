import QtQuick
import QtQuick.Shapes
import "../../composables"

// Both wheels use the same rounded annular path and staggered entrance.
Item {
    id: slice
    required property int index
    required property int count
    required property real outer
    required property real inner
    property real gap: 8
    property real push: 12
    property color activeColor: Theme.primaryFill
    property bool showRim: false
    property bool glass: false
    readonly property real step: 2 * Math.PI / Math.max(1, count)
    function replay() {
        scale = 0;
        entrance.restart();
    }
    readonly property bool single: count === 1
    required property bool highlighted
    readonly property real angle: index * slice.step
    readonly property real distance: (slice.outer + slice.inner) / 2
    property real pop: highlighted ? 1 : 0
    anchors.centerIn: parent
    anchors.horizontalCenterOffset: single ? 0 : Math.sin(angle) * pop * slice.push
    anchors.verticalCenterOffset: single ? 0 : -Math.cos(angle) * pop * slice.push
    width: parent.width
    height: width
    z: highlighted ? 1 : 0
    scale: 0
    SequentialAnimation {
        id: entrance
        running: true
        PauseAnimation {
            duration: slice.index * 50
        }
        NumberAnimation {
            target: slice
            property: "scale"
            from: 0
            to: 1
            duration: 350
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on pop {
        NumberAnimation {
            duration: 1000
            easing.type: Easing.OutElastic
            easing.amplitude: 1.1
            easing.period: 0.45
        }
    }
    Canvas {
        id: wedge
        objectName: slice.glass ? "wheelGlass" : ""
        anchors.fill: parent
        opacity: slice.glass ? (slice.highlighted ? 0.64 : 0.48) : 1
        Behavior on opacity {
            NumberAnimation {
                duration: 400
            }
        }
        // The native blur region uses the same inset arcs and rounded stroke.
        readonly property real corner: slice.single ? 0 : Math.min(12, slice.inner * 0.24)
        readonly property real outerRadius: slice.outer - corner
        readonly property real innerRadius: slice.inner + corner
        readonly property real inset: slice.single ? 0 : corner + slice.gap / 2
        readonly property real outerAngle: slice.step / 2 - Math.asin(inset / outerRadius)
        readonly property real innerAngle: slice.step / 2 - Math.asin(inset / innerRadius)
        readonly property real direction: slice.angle - Math.PI / 2
        scale: slice.single ? 1 + slice.pop * 0.05 : 1
        readonly property color tint: slice.highlighted ? slice.activeColor : Theme.surfaceContainerHigh
        onTintChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onOuterAngleChanged: requestPaint()
        onInnerAngleChanged: requestPaint()
        onDirectionChanged: requestPaint()
        onPaint: {
            const ctx = getContext('2d');
            ctx.reset();
            if (slice.outer <= 0)
                return;
            ctx.translate(width / 2, height / 2);
            ctx.rotate(direction);
            ctx.beginPath();
            ctx.arc(0, 0, outerRadius, -outerAngle, outerAngle);
            ctx.arc(0, 0, innerRadius, innerAngle, -innerAngle, true);
            ctx.closePath();
            ctx.fillStyle = tint;
            ctx.fill();
            if (corner > 0) {
                ctx.lineWidth = corner * 2;
                ctx.lineJoin = 'round';
                ctx.strokeStyle = tint;
                ctx.stroke();
            }
        }
    }
    // Keep the accent opaque independently of the glass fill.
    Shape {
        anchors.fill: parent
        scale: wedge.scale
        visible: slice.showRim && slice.highlighted
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.primary
            strokeWidth: 4
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"
            PathAngleArc {
                centerX: slice.width / 2
                centerY: slice.height / 2
                radiusX: slice.outer - 2
                radiusY: radiusX
                startAngle: (wedge.direction - wedge.outerAngle) * 180 / Math.PI
                sweepAngle: wedge.outerAngle * 360 / Math.PI
            }
        }
    }
}
