pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import QtQuick.Controls
import QtQuick.Controls.impl as Impl
import "../../composables"
import "../../utils"

Shape {
    id: file
    property color color: Theme.primaryFill
    readonly property color bottomColor: Qt.darker(Utils.overlayShade(color, 0.75), 1.25)
    property url icon
    property string ext
    property color iconColor: Theme.folderGlyph
    readonly property real unit: Math.min(width, height) / 50
    implicitWidth: 50
    implicitHeight: 50
    fillMode: Shape.PreserveAspectFit
    horizontalAlignment: Shape.AlignHCenter
    verticalAlignment: Shape.AlignVCenter
    preferredRendererType: Shape.CurveRenderer

    // Preserve the SVG viewBox: the page alone spans x=6..44, not x=0..50.
    ShapePath {
        strokeWidth: -1
        fillColor: Qt.alpha(file.color, 0)
        PathSvg { path: "M0 0H50V50H0Z" }
    }

    ShapePath {
        strokeWidth: -1
        fillGradient: LinearGradient {
            x1: 25; y1: 0; x2: 25; y2: 50
            GradientStop { position: 0; color: file.color }
            GradientStop { position: 1; color: file.bottomColor }
        }
        PathSvg { path: "M43.9989 46.7311V12.3671H44L31.0985 3.05176e-05H9.41016C7.52688 3.05176e-05 6 1.46366 6 3.26894V46.7311C6 48.5364 7.52688 50 9.41016 50H40.5888C42.4721 50 43.9989 48.5364 43.9989 46.7311Z" }
    }
    ShapePath {
        strokeWidth: -1
        // The fold overlays the already shaded page at each height.
        fillGradient: LinearGradient {
            x1: 25; y1: 0; x2: 25; y2: 50
            GradientStop { position: 0; color: Qt.darker(file.color, 1.3) }
            GradientStop { position: 1; color: Qt.darker(file.bottomColor, 1.3) }
        }
        PathSvg { path: "M43.999 12.3671H31.0975V8.70228e-06L43.999 12.3671Z" }
    }
    Impl.ColorImage {
        id: glyph
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 10 * file.unit
        width: 19 * file.unit
        height: width
        sourceSize: Qt.size(Math.ceil(width), Math.ceil(height))
        source: file.icon
        color: file.iconColor
    }
    Label {
        visible: !file.icon.toString()
        anchors.centerIn: glyph
        width: 34 * file.unit
        height: glyph.height
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        fontSizeMode: Text.Fit
        minimumPixelSize: 1
        font.pixelSize: Math.max(1, Theme.type.bodySmall * file.unit)
        font.bold: true
        color: file.iconColor
        text: "." + (file.ext || "ext").toUpperCase()
    }
}