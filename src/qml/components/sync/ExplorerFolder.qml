pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import QtQuick.Effects
import "../../composables"

Item {
    id: folder
    required property bool activeHover
    required property int paperCount
    property string caption: ""
    implicitWidth: 160
    implicitHeight: 160

    // Use one fixed coordinate space for the paper fan, blur mask and glass edge.
    Item {
        anchors.centerIn: parent
        width: 160
        height: 160
        scale: Math.min(folder.width, folder.height) / width

        Item {
            id: stack
            anchors.fill: parent
            property real lift: folder.activeHover ? 1 : 0
            property real sideLift: folder.activeHover ? 1 : 0
            Behavior on lift {
                Bounce {}
            }
            Behavior on sideLift {
                SequentialAnimation {
                    PauseAnimation {
                        duration: 81
                    }
                    Bounce {}
                }
            }
            Rectangle {
                x: 4
                y: 24
                width: 152
                height: 124
                radius: Theme.radius(16)
                color: Theme.surfaceContainerHigh
            }
            Repeater {
                model: folder.paperCount
                Shape {
                    id: sheet
                    required property int index
                    readonly property int slot: folder.paperCount === 1 ? 2 : index
                    readonly property color paper: Qt.darker(Theme.folderPaper, 1.24 - slot * 0.12)
                    readonly property real motion: slot === 2 ? stack.lift : stack.sideLift
                    x: folder.paperCount === 1 ? 42 : [20, 63, 49][slot] + [-9, 9, 0][slot] * motion
                    y: [36, 39, 27][slot] - motion * [12, 14, 14][slot]
                    width: 76
                    height: 98
                    rotation: [-14, 15, 1][slot] + [-7, 7, 0][slot] * motion
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: -1
                        fillColor: sheet.paper
                        PathSvg {
                            path: "M5 0 H56 L76 20 V93 Q76 98 71 98 H5 Q0 98 0 93 V5 Q0 0 5 0 Z"
                        }
                    }
                    ShapePath {
                        strokeWidth: -1
                        fillColor: Qt.darker(sheet.paper, 1.14)
                        PathSvg {
                            path: "M56 0 V16 Q56 20 60 20 H76 Z"
                        }
                    }
                }
            }
        }
        Front {
            id: mask
            visible: false
            layer.enabled: true
        }
        // Blur only the backing and papers under the flap, leaving the exposed tops sharp.
        MultiEffect {
            anchors.fill: parent
            source: stack
            blurEnabled: true
            blurMax: 48
            blur: 1
            autoPaddingEnabled: false
            maskEnabled: true
            maskSource: mask
        }
        Front {
            tint: Qt.alpha(Qt.tint(Theme.surfaceContainerHigh, Qt.alpha(Theme.dark ? Theme.primary : Theme.primaryContainer, 0.38)), 0.80)
            edge: Qt.alpha(Theme.primary, 0.36)
        }
    }
    component Bounce: NumberAnimation {
        duration: 800
        easing.type: Easing.OutElastic
        easing.amplitude: 1.1
        easing.period: 0.45
    }

    component Front: Shape {
        id: face
        property color tint: Theme.surfaceContainer
        property color edge: 'transparent'
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 1.5
            strokeColor: face.edge
            fillColor: face.tint
            PathSvg {
                // Move the lip with the paper bounce, keeping the lower corners fixed.
                path: {
                    const r = Theme.radius(17), top = 47 + 9 * stack.lift;
                    // The tab curve ends at x 138, so the corner beside it has 21 to work with.
                    const right = Math.min(r, 21);
                    return `M1 ${top + r} q0 ${-r} ${r} ${-r} H88 c16 0 18 14 34 14 H${159 - right} q${right} 0 ${right} ${right} V${158 - r} Q159 158 ${159 - r} 158 H${1 + r} Q1 158 1 ${158 - r} Z`;
                }
            }
        }
    }
    Label {
        visible: folder.caption.length > 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Math.round(folder.width * 0.13)
        text: folder.caption
        textFormat: Text.PlainText
        color: Theme.surfaceText
        font.pixelSize: Theme.type.labelLarge
        elide: Text.ElideMiddle
    }
}
