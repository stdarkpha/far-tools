pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import "../../composables"

Item {
    id: light
    // Rounded at full resolution: a clip inside the scaled-up map smears the corners.
    layer.enabled: true
    layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: corners
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
    Rectangle {
        id: corners
        anchors.fill: parent
        visible: false
        layer.enabled: true
        topRightRadius: Theme.radius(28)
        bottomRightRadius: Theme.radius(28)
    }
    // Low-resolution light map. Each row samples the blurred edges of two
    // independent waves; the soft texture scales up without a full-size blur pass.
    Canvas {
        id: waves
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: 112
        height: 180
        transform: Scale {
            origin.x: waves.width
            origin.y: waves.height
            xScale: light.width / waves.width
            yScale: light.height / waves.height
        }
        smooth: true
        readonly property color accent: Qt.hsla(Theme.primary.hslHue, Math.max(0.88, Theme.primary.hslSaturation), 0.49, 1)
        property real backTravel: Math.random()
        property real frontTravel: Math.random()
        readonly property real backSpeed: 0.09 + Math.random() * 0.05
        readonly property real frontSpeed: 0.24 + Math.random() * 0.10
        readonly property var heights: Array.from({
            length: 256
        }, () => Math.random())

        property real elapsed: 0

        // Animate each crest independently of the downward flow, once per paint.
        function crest(i) {
            const phase = elapsed * 0.85 * (1.15 + 0.8 * heights[(i + 192) & 255]) + 2 * Math.PI * heights[(i + 64) & 255];
            return {
                center: i + 0.3 + 0.4 * heights[(i + 64) & 255],
                spread: 0.22 + 0.09 * heights[(i + 128) & 255] + 0.04 * Math.sin(phase - 0.8),
                amplitude: (0.64 + 0.36 * heights[i & 255]) * (0.6 + 0.4 * Math.sin(phase))
            };
        }
        function profile(t, crests) {
            const base = Math.floor(t);
            let reach = 0;
            for (let i = base - 1; i <= base + 1; i++) {
                const wave = crests[i] ?? (crests[i] = crest(i));
                const d = (t - wave.center) / wave.spread;
                reach += wave.amplitude * Math.exp(-0.5 * d * d);
            }
            return reach;
        }
        Timer {
            interval: 40
            running: light.visible
            repeat: true
            onTriggered: {
                waves.elapsed += interval / 1000;
                waves.backTravel += waves.backSpeed * interval / 1000;
                waves.frontTravel += waves.frontSpeed * interval / 1000;
                waves.requestPaint();
            }
        }
        function band(c, y, x, blur, color, strength) {
            const g = c.createLinearGradient((x - blur) * width, 0, (x + blur) * width, 0);
            g.addColorStop(0, Qt.alpha(color, 0));
            g.addColorStop(0.25, Qt.alpha(color, strength * 0.08));
            g.addColorStop(0.5, Qt.alpha(color, strength * 0.5));
            g.addColorStop(0.75, Qt.alpha(color, strength * 0.92));
            g.addColorStop(1, Qt.alpha(color, strength));
            c.fillStyle = g;
            c.fillRect(0, y, width, 1);
        }
        onPaint: {
            const c = getContext('2d');
            c.reset();
            const depth = Math.min(1, light.height / Math.max(1, light.width));
            const crests = {};
            for (let y = 0; y < height; y++) {
                const u = y / height;
                const back = 0.95 - 0.19 * depth * profile((u - backTravel) * 1.85, crests);
                const front = 1.06 - 0.11 * depth * profile((u - frontTravel) * 2.6 + 32, crests);
                band(c, y, back, 0.25, accent, 0.94);
                band(c, y, front, 0.14, Theme.folderGlyph, 0.82);
            }
        }
    }
    Canvas {
        id: matrix
        z: 1
        anchors.top: parent.top
        anchors.right: parent.right
        width: Math.min(224, parent.width)
        height: Math.min(224, parent.height * 0.45)
        property var levels: []
        Timer {
            interval: 120
            repeat: true
            running: light.visible
            onTriggered: matrix.requestPaint()
        }
        onPaint: {
            const c = getContext('2d');
            c.reset();

            c.fillStyle = Theme.folderGlyph;
            let i = 0;
            for (let x = width - 12; x > 0; x -= 10) {
                for (let y = 12; y < height; y += 10) {
                    const clearance = Math.min(1, Math.hypot(Math.max(0, width - x - 120), y - 32) / 48);
                    const fade = clearance * Math.max(0, 1 - Math.hypot((width - x) / width, y / height));
                    if (levels[i] === undefined || Math.random() < 0.04)
                        levels[i] = Math.random() ** 3;
                    c.globalAlpha = fade * (0.22 + levels[i] * 0.78);
                    c.fillRect(x, y, 4, 4);
                    i++;
                }
            }
        }
    }
}
