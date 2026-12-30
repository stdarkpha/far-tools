pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.impl as Impl
import QtQuick.Shapes
import "../../composables"

// Stock controls cannot be an arbitrarily small cell with cursor-driven art.
Rectangle {
    id: card
    required property color tint
    required property string title
    required property string bytes
    required property url symbol
    required property bool active
    property bool interactive: true
    readonly property alias hovered: pointer.hovered
    signal tapped

    readonly property bool roomy: width >= 144 && height >= 112
    readonly property bool art: width >= 56 && height >= 88
    readonly property var amount: /^(.*\S)\s(\S+)$/.exec(bytes.replace(/[.,]0(?=\s)/, "")) ?? [bytes, bytes, ""]

    // The light rests low in the card, then chases the cursor.
    property real lightX: pointer.hovered ? pointer.point.position.x / width : 0.5
    property real lightY: pointer.hovered ? pointer.point.position.y / height : 0.85
    Behavior on lightX {
        NumberAnimation {
            duration: 400
            easing.type: Easing.OutCubic
        }
    }
    Behavior on lightY {
        NumberAnimation {
            duration: 400
            easing.type: Easing.OutCubic
        }
    }

    // Water: `swell` eases the flow in on hover and lets it coast to a stop.
    property real swell: hovered ? 1 : 0
    property real phase: 0
    Behavior on swell {
        NumberAnimation {
            duration: 400
            easing.type: Easing.InOutCubic
        }
    }
    FrameAnimation {
        running: card.art && card.swell > 0
        onTriggered: card.phase = (card.phase + frameTime * card.swell * 2) % (2 * Math.PI)
    }

    function shade(lightness, alpha) {
        return Qt.hsla(tint.hslHue, tint.hslSaturation, lightness, alpha);
    }
    // Rising phase carries the crests left. Whole multiples of it keep the loop seamless.
    function wave(level, swing) {
        const s = height * swing;
        // Stay below the size text on short cards, also when pulled up.
        const top = label.y + label.implicitHeight + 4 + Math.abs(s) / 2;
        const y = Math.max(height * level, top);
        const pull = Math.max(height * (lightY - 0.85) * 0.2, top - y);
        const at = u => {
            const turn = 2 * Math.PI * u;
            const flow = Math.sin(turn + phase + swing * 4) + 0.35 * Math.sin(2 * turn + phase);
            // The surface bulges towards the light.
            return y + s * 0.35 * flow + pull * Math.exp(-8 * (u - lightX) ** 2);
        };
        const steps = 16;
        let path = `M0 ${at(0)}`;
        for (let i = 1; i < steps; i++) {
            const u = i / steps;
            const end = i === steps - 1 ? 1 : u + 0.5 / steps;
            path += ` Q${width * u} ${at(u)} ${width * end} ${end === 1 ? at(1) : (at(u) + at(u + 1 / steps)) / 2}`;
        }
        return path;
    }

    radius: Math.min(Theme.radius(12), width / 6, height / 6)
    gradient: Gradient {
        GradientStop {
            position: 0
            color: card.shade(0.24, 1)
        }
        GradientStop {
            position: 0.5
            color: card.shade(0.12, 1)
        }
        GradientStop {
            position: 1
            color: card.shade(card.art ? 0.16 : 0.36, 1)
        }
    }
    scale: tap.pressed ? 0.97 : 1
    Behavior on scale {
        NumberAnimation {
            duration: tap.pressed ? 90 : 400
            easing.type: Easing.OutCubic
        }
    }
    opacity: 0
    Component.onCompleted: opacity = 1
    Behavior on opacity {
        NumberAnimation {
            duration: 400
            easing.type: Easing.OutCubic
        }
    }

    component Glow: Shape {
        id: glow
        required property real centerX
        required property real centerY
        required property real reach
        required property color core
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        // Filling the card's own outline keeps the glow inside its corners.
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: glow.centerX
                centerY: glow.centerY
                focalX: centerX
                focalY: centerY
                centerRadius: glow.reach
                GradientStop {
                    position: 0
                    color: glow.core
                }
                GradientStop {
                    position: 0.45
                    color: Qt.alpha(glow.core, glow.core.a * 0.5)
                }
                GradientStop {
                    position: 1
                    color: Qt.alpha(glow.core, 0)
                }
            }
            PathRectangle {
                width: glow.width
                height: glow.height
                radius: card.radius
            }
        }
    }
    component Strand: ShapePath {
        id: strand
        required property string line
        property real thickness: 1
        property real glare: 0.5
        strokeWidth: thickness
        strokeColor: Qt.alpha(Theme.folderGlyph, glare)
        fillColor: "transparent"
        PathSvg {
            path: strand.line
        }
    }
    component Veil: ShapePath {
        id: veil
        required property string line
        property real glare: 0.2
        strokeWidth: -1
        // Fades out before the bottom edge, so it needs no corner clipping.
        fillGradient: LinearGradient {
            y1: card.height * 0.5
            y2: card.height * 0.92
            GradientStop {
                position: 0
                color: Qt.alpha(Theme.folderGlyph, veil.glare)
            }
            GradientStop {
                position: 1
                color: Qt.alpha(Theme.folderGlyph, 0)
            }
        }
        PathSvg {
            path: `${veil.line} V${card.height * 0.92} H0 Z`
        }
    }

    Loader {
        anchors.fill: parent
        active: card.art
        sourceComponent: Glow {
            centerX: width / 2
            centerY: height * 0.85
            reach: Math.max(width, height) * 0.6
            core: card.shade(0.5, 0.95)
        }
    }
    Glow {
        centerX: card.lightX * width
        centerY: card.lightY * height
        reach: Math.max(48, Math.min(width, height) * 0.7)
        core: card.shade(0.64, 0.8)
        opacity: card.active || card.hovered ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: 400
                easing.type: Easing.OutCubic
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: card.art
        sourceComponent: Shape {
            preferredRendererType: Shape.CurveRenderer
            Veil {
                line: card.wave(0.64, -0.14)
                glare: 0.12
            }
            Veil {
                line: card.wave(0.62, 0.16)
                glare: 0.24
            }
            Strand {
                line: card.wave(0.64, -0.14)
                glare: 0.2
            }
            Strand {
                line: card.wave(0.62, 0.16)
                thickness: 2
                glare: 0.75
            }
            Strand {
                line: card.wave(0.635, 0.14)
                glare: 0.4
            }
            Strand {
                line: card.wave(0.65, 0.12)
                glare: 0.24
            }
        }
    }

    component Ink: Text {
        textFormat: Text.PlainText
        color: Theme.folderGlyph
        elide: Text.ElideRight
        // Keeps text readable when the light passes behind it.
        style: Text.Raised
        styleColor: card.shade(0.1, 0.8)
    }
    Column {
        id: label
        anchors.fill: parent
        anchors.margins: card.roomy ? 16 : card.art ? 8 : 4
        visible: card.width >= 40 && card.height >= 20
        clip: true
        Row {
            width: parent.width
            spacing: 8
            Impl.ColorImage {
                id: glyph
                visible: card.roomy
                anchors.verticalCenter: parent.verticalCenter
                source: card.symbol
                sourceSize: Qt.size(20, 20)
                color: Theme.folderGlyph
            }
            Ink {
                width: parent.width - (glyph.visible ? glyph.width + parent.spacing : 0)
                text: card.title
                font.pixelSize: card.roomy ? Theme.type.titleMedium : card.art ? Theme.type.labelMedium : 8
                font.weight: Font.DemiBold
            }
        }
        Row {
            visible: card.height >= 36
            spacing: 4
            Ink {
                id: number
                text: card.amount[1]
                font.pixelSize: card.roomy ? Math.max(28, Math.min(48, card.width / 6, card.height / 6)) : card.art ? 16 : 8
            }
            Ink {
                anchors.baseline: number.baseline
                text: card.amount[2]
                font.pixelSize: card.roomy ? Theme.type.titleMedium : 8
                font.weight: Font.Medium
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "transparent"
        border.width: card.active && card.art ? 2 : 1
        border.color: card.active ? Theme.folderGlyph : card.shade(0.55, 0.7)
        Behavior on border.color {
            ColorAnimation {
                duration: 400
            }
        }
    }

    Accessible.role: Accessible.Button
    Accessible.name: title + ", " + bytes
    Accessible.onPressAction: if (interactive)
        tapped()
    HoverHandler {
        id: pointer
        cursorShape: card.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
    TapHandler {
        id: tap
        enabled: card.interactive
        onTapped: card.tapped()
    }
}
