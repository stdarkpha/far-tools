import QtQuick
import QtQuick.Shapes
import QtQuick.Controls.impl as ControlsImpl
import "../../composables"
import "../../utils"

// Preserve the original folder.vue paths and place the glyph in its 47-unit view box.
Shape {
    id: folder
    property color color: Theme.primaryFill
    property url icon: "../../assets/icons/items-grid-small-16.svg"
    property color iconColor: Theme.folderGlyph
    implicitWidth: 47
    implicitHeight: 47
    fillMode: Shape.PreserveAspectFit
    horizontalAlignment: Shape.AlignHCenter
    verticalAlignment: Shape.AlignVCenter
    preferredRendererType: Shape.CurveRenderer

    property bool externalHover: false
    readonly property bool active: hover.hovered || externalHover
    HoverHandler { id: hover }
    onActiveChanged: {
        const current = motion.offset
        transition.stop()
        motion.start = current
        motion.end = active ? -4.7 : 0
        transition.start()
    }
    QtObject {
        id: motion
        property real start: 0
        property real end: 0
        property real progress: 1
        readonly property real offset: start + (end - start) * Utils.easeOutElastic(progress)
    }
    NumberAnimation {
        id: transition
        target: motion
        property: "progress"
        from: 0
        to: 1
        duration: 1200
    }


    // Back
    ShapePath {
        strokeWidth: -1
        fillGradient: LinearGradient {
            x1: 23.4469; y1: 0; x2: 23.4469; y2: 23.4469
            GradientStop { position: 0; color: folder.color }
            GradientStop { position: 1; color: Qt.darker(Utils.overlayShade(folder.color, 1), 1.4) }
        }
        PathSvg { path: "M39.2349 0H7.65894C3.42902 0 0 3.42902 0 7.65894V39.2349C0 43.4648 3.42902 46.8939 7.65894 46.8939H39.2349C43.4648 46.8939 46.8939 43.4648 46.8939 39.2349V7.65894C46.8939 3.42902 43.4648 0 39.2349 0Z" }
    }
    // Clip the translated paper below the flap, keeping the Shape bounds fixed.
    ShapePath {
        strokeWidth: -1
        fillColor: Theme.folderPaper
        PathSvg {
            path: `M39.2349 ${3.64806 + motion.offset}H7.66116
                   c-2.21637 0 -4.01309 1.79673 -4.01309 4.01309
                   v26H43.248v-26
                   c0 -2.21636 -1.7967 -4.01309 -4.0131 -4.01309Z`
        }
    }
    // Front
    ShapePath {
        strokeWidth: -1
        fillGradient: LinearGradient {
            x1: 23.4469; y1: 12.7649 - motion.offset; x2: 23.4469; y2: 46.8939
            GradientStop { position: 0; color: folder.color }
            GradientStop { position: 1; color: Qt.darker(Utils.overlayShade(folder.color, 0.75), 1.25) }
        }
        PathSvg {
            path: `M19.7889 ${17.497 - motion.offset}l-3.2897 -3.2897
                   c-0.9225 -0.9225 -2.1769 -1.4424 -3.4821 -1.4424H2.37157
                   c-1.30967 0 -2.37157 1.0619 -2.37157 2.3716
                   V39.2349C0 43.4648 3.42904 46.8939 7.65894 46.8939H39.2349
                   C43.4648 46.8939 46.8939 43.4648 46.8939 39.2349
                   V${21.311 - motion.offset}c0 -1.3097 -1.0619 -2.3716 -2.3716 -2.3716H23.2688
                   c-1.3052 0 -2.5574 -0.5199 -3.4821 -1.4424Z`
        }
    }

    ControlsImpl.ColorImage {
        readonly property real unit: Math.min(folder.width, folder.height) / 47
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 10 * unit
        width: 19 * unit
        height: width
        sourceSize: Qt.size(Math.ceil(width), Math.ceil(height))
        source: folder.icon
        color: folder.iconColor
    }
}
