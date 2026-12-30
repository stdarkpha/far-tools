pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.impl as Impl
import "../../composables"
import "../global" as Global

Item {
    id: reel
    required property var files
    required property int milliseconds
    signal trigger
    signal landed
    signal browse(var file)
    readonly property bool rolling: spin.running
    readonly property real axis: width * 0.78
    readonly property real pitch: Math.max(56, Math.min(104, height / 6.5))
    readonly property int radius: Math.ceil(height / pitch / 2) + 1
    property int direction: 1
    property real position: 0
    property int destination: 0
    property int shift: 0
    property real seam: Infinity
    readonly property var current: at(Math.round(position))

    function at(index) {
        if (!files.length)
            return null;
        const n = index + (index * direction >= seam ? shift : 0);
        return files[((n % files.length) + files.length) % files.length];
    }
    function center(index) {
        glide.stop();
        spin.stop();
        seam = Infinity;
        position = Math.max(0, index);
    }
    function run(index) {
        glide.stop();
        destination = index;
        // Splice the destination neighbourhood into a bounded journey, even for huge pools.
        const steps = 2 * radius + Math.round(milliseconds / 110);
        spin.to = Math.round(position) + direction * steps;
        shift = index - spin.to;
        seam = direction * spin.to - radius - 1;
        spin.start();
    }
    NumberAnimation {
        id: spin
        target: reel
        property: "position"
        duration: reel.milliseconds
        easing.type: Easing.OutCubic
        onFinished: {
            reel.center(reel.destination);
            reel.direction *= -1;
            reel.landed();
        }
    }
    function scrollTo(index) {
        glide.stop();
        glide.to = index;
        glide.start();
    }
    NumberAnimation {
        id: glide
        target: reel
        property: "position"
        duration: 400
        easing.type: Easing.OutCubic
        onFinished: if (reel.current)
            reel.browse(reel.current)
    }
    Item {
        width: reel.axis
        height: reel.height
        enabled: !reel.rolling && reel.files.length > 0
        WheelHandler {
            onWheel: event => {
                const dy = event.angleDelta.y || event.pixelDelta.y;
                if (dy)
                    reel.scrollTo(Math.round(glide.running ? glide.to : reel.position) - Math.sign(dy));
            }
        }
        DragHandler {
            id: drag
            target: null
            xAxis.enabled: false
            property real start
            onActiveChanged: {
                if (active) {
                    glide.stop();
                    start = reel.position;
                } else if (!reel.rolling)
                    reel.scrollTo(Math.round(reel.position));
            }
            onActiveTranslationChanged: if (active)
                reel.position = start - activeTranslation.y / reel.pitch
        }
    }
    // The rail bends around the stationary roll button.
    Canvas {
        id: rail
        width: reel.width
        readonly property real centerX: roll.x + roll.width / 2
        readonly property color surface: Theme.surfaceContainer
        onCenterXChanged: requestPaint()
        onSurfaceChanged: requestPaint()
        height: reel.height
        property color accent: Theme.primary
        onAccentChanged: requestPaint()
        onPaint: {
            const c = getContext('2d');
            c.reset();
            const y = height / 2;
            const light = c.createRadialGradient(centerX, y, 0, centerX, y, 176);
            light.addColorStop(0, Qt.alpha(accent, 0.32));
            light.addColorStop(0.65, Qt.alpha(accent, 0.14));
            light.addColorStop(1, Qt.alpha(accent, 0));

            c.fillStyle = light;
            c.fillRect(0, 0, width, height);
            const line = c.createLinearGradient(0, 0, 0, height);
            for (const a of [0, 0.35, 0.5, 0.65, 1])
                line.addColorStop(a, Qt.alpha(accent, a === 0.5 ? 1 : a === 0 || a === 1 ? 0 : 0.26));
            c.strokeStyle = line;
            c.lineWidth = 2;
            c.beginPath();
            const x = reel.axis;
            c.moveTo(x, 0);
            c.lineTo(x, y - 92);
            c.bezierCurveTo(x, y - 48, x - 29, y - 44, x - 29, y);
            c.bezierCurveTo(x - 29, y + 44, x, y + 48, x, y + 92);
            c.lineTo(x, height);
            c.lineTo(width + 2, height + 2);
            c.lineTo(width + 2, -2);
            c.fillStyle = surface;
            c.fill();
            c.stroke();
        }
    }
    Repeater {
        model: 2 * reel.radius + 1
        Item {
            id: entry
            required property int index
            readonly property int number: Math.floor(reel.position) + index - reel.radius
            readonly property var file: reel.at(number)
            readonly property real offset: (number - reel.position) * reel.pitch
            readonly property bool nearest: number === Math.round(reel.position)
            y: reel.height / 2 + offset
            width: reel.axis
            opacity: Math.max(0, 1 - Math.pow(Math.abs(offset) / (reel.height / 2), 1.45))
            Repeater {
                model: 5
                Rectangle {
                    required property int index
                    readonly property real distance: entry.offset + y
                    y: index * reel.pitch / 5
                    width: index ? 8 : entry.nearest ? 32 : 22
                    height: index ? 1 : 2
                    x: entry.width - width - 16 - 29 * Math.exp(-distance * distance / 3300)
                    color: index ? Theme.outlineVariant : entry.nearest ? Theme.primary : Theme.outline
                    opacity: index ? 0.45 : 0.85
                }
            }
            Label {
                width: Math.max(0, entry.width - 60 - 29 * Math.exp(-entry.offset * entry.offset / 3300))
                y: -height / 2
                text: entry.file?.name ?? ''
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                horizontalAlignment: Text.AlignRight
                color: entry.nearest || hover.hovered ? Theme.primary : Theme.surfaceText
                font.pixelSize: entry.nearest ? Theme.type.titleMedium : Theme.type.labelLarge
                font.weight: entry.nearest ? Font.DemiBold : Font.Normal
                topPadding: 12
                bottomPadding: 12
                enabled: !reel.rolling && !!entry.file
                HoverHandler {
                    id: hover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: reel.scrollTo(entry.number)
                }
            }
        }
    }
    Global.ActionToolButton {
        id: roll
        width: Math.min(100, reel.width * 0.23)
        height: width
        x: reel.width - width
        y: (reel.height - height) / 2
        hoverEnabled: true
        text: reel.files.length ? (reel.direction === 1 ? qsTr("Roll upward") : qsTr("Roll downward")) : qsTr("Choose files")
        enabled: !reel.rolling
        onClicked: reel.trigger()
        Global.HoverTip {}
        padding: 0
        background: Item {
            // One clock keeps the three expanding discs evenly staggered.
            id: dialBackground
            property real phase: 0
            NumberAnimation on phase {
                from: 0
                to: 1
                duration: 3600
                loops: Animation.Infinite
                running: reel.visible
            }
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    readonly property real progress: (dialBackground.phase + index / 3) % 1
                    anchors.fill: parent
                    radius: width / 2
                    color: Theme.surfaceText
                    scale: 1.5 * (1 - Math.pow(1 - progress, 3))
                    opacity: Math.pow(1 - progress, 1.8)
                }
            }
            Canvas {
                id: facePlate
                anchors.fill: parent
                property color face: Theme.surface
                property color ink: Theme.surfaceText
                property color rim: roll.hovered || reel.rolling ? Theme.primary : Theme.surfaceText
                Behavior on rim {
                    ColorAnimation {
                        duration: 400
                    }
                }
                onFaceChanged: requestPaint()
                onInkChanged: requestPaint()
                onRimChanged: requestPaint()
                onPaint: {
                    const c = getContext('2d');
                    c.reset();
                    const r = width / 2;
                    c.translate(r, r);
                    const dial = c.createRadialGradient(0, r, 0, 0, r, r * 1.64);
                    dial.addColorStop(0, Qt.tint(face, Qt.alpha(ink, 0.24)));
                    dial.addColorStop(0.2, Qt.tint(face, Qt.alpha(ink, 0.07)));
                    dial.addColorStop(1, face);
                    const edge = c.createLinearGradient(0, -r, 0, r);
                    edge.addColorStop(0, Qt.alpha(rim, 0.82));
                    edge.addColorStop(0.32, Qt.alpha(rim, 0.12));
                    edge.addColorStop(0.76, Qt.alpha(rim, 0.28));
                    edge.addColorStop(1, rim);
                    c.beginPath();
                    c.arc(0, 0, r - 1, 0, 2 * Math.PI);
                    c.fillStyle = dial;
                    c.fill();
                    c.strokeStyle = edge;
                    c.lineWidth = 1.25;
                    c.stroke();
                }
            }
            Canvas {
                anchors.fill: parent
                property color rim: facePlate.rim
                onRimChanged: requestPaint()
                NumberAnimation on rotation {
                    from: 0
                    to: 360
                    duration: 4800
                    loops: Animation.Infinite
                    running: reel.visible
                    paused: !roll.hovered
                }
                onPaint: {
                    const c = getContext('2d');
                    c.reset();
                    const r = width / 2;
                    c.translate(r, r);
                    c.lineWidth = 1.25;
                    for (let i = -28; i <= 28; i++) {
                        const a = i * Math.PI / 36;
                        const size = i % 6 === 0 ? 0.66 : 0.73;
                        c.beginPath();
                        c.moveTo(Math.sin(a) * r * size, -Math.cos(a) * r * size);
                        c.lineTo(Math.sin(a) * r * 0.87, -Math.cos(a) * r * 0.87);
                        c.strokeStyle = Qt.alpha(rim, (1 - Math.abs(i) / 32) * (i % 6 === 0 ? 0.68 : 0.32));
                        c.stroke();
                    }
                }
            }
        }
        contentItem: Item {
            id: arrows
            rotation: reel.direction === 1 ? 180 : 0
            Behavior on rotation {
                NumberAnimation {
                    duration: 400
                    easing.type: Easing.InOutCubic
                }
            }
            property real pulse: 0
            NumberAnimation on pulse {
                from: 0
                to: 1
                duration: reel.rolling ? 420 : 1500
                loops: Animation.Infinite
                running: reel.visible
            }
            Repeater {
                model: 3
                Impl.ColorImage {
                    required property int index
                    anchors.centerIn: parent
                    readonly property real offset: (index + arrows.pulse) / 1.5 - 1
                    anchors.verticalCenterOffset: offset * roll.height * 0.25
                    scale: (1 - 0.62 * Math.abs(offset)) * roll.width / 100
                    source: "../../assets/icons/chevron-down.svg"
                    sourceSize: Qt.size(32, 32)
                    color: roll.hovered ? Theme.primary : Theme.surfaceText
                    Behavior on color {
                        ColorAnimation {
                            duration: 400
                        }
                    }
                    opacity: Math.pow(Math.cos(offset * Math.PI / 2), 2)
                }
            }
        }
    }
}
