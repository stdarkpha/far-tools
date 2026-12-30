pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import QtQuick.Layouts
import "../../composables"
import "../global" as Global
import "../../utils/Space.js" as Space

// The folder in the middle, its items as bubbles around it, details on the right.
Item {
    id: cluster
    required property var items
    required property string folder
    required property real total
    required property var picked
    // Scan reports of opened folders, by URL.
    required property var reports
    required property string emptyText
    signal toggle(string url)
    signal tick(real dt)

    // ponytail: 40 bubbles, the rest merged into one; the other views list more.
    readonly property var tiles: Space.tiles(items, 40)
    readonly property var packed: Space.pack(tiles, steps(width))

    // The picked bubble takes the centre at hub size and the others make way.
    // Empty when the picked item is filtered out or merged.
    readonly property string focusUrl: picked && tiles.some(t => t.url === picked.url) ? picked.url : ""
    readonly property var chosen: nodeOf(focusUrl)
    readonly property var inner: focusUrl && reports[focusUrl] ? Space.tiles(reports[focusUrl].items, 24) : []
    readonly property var innerPack: Space.pack(inner, steps(width - panel.width))
    // Outlives `inner`, so the contents can fade out where they were.
    property var brood: []
    property var broodPack: innerPack
    property string broodUrl: ""
    readonly property var broodHome: nodeOf(broodUrl)
    onInnerChanged: {
        if (inner.length) {
            const fresh = broodUrl !== focusUrl || fold === 0;
            broodUrl = focusUrl;
            broodPack = innerPack;
            if (fresh) {
                refold.stop();
                fold = 1;
                bloom = 0;
                unfold.restart();
            }
            brood = inner;
        }
        refold.to = inner.length ? 1 : 0;
        refold.restart();
    }
    onInnerPackChanged: if (inner.length)
        broodPack = innerPack
    // Linear, like `burst`: each bubble eases its own stretch of it, see `grown`.
    property real bloom: 0
    // Shrinks all contents together on close, without the random delays.
    property real fold: 0
    NumberAnimation {
        id: refold
        target: cluster
        property: "fold"
        duration: 400
        easing.type: Easing.InOutCubic
    }
    readonly property color broodTint: tint(tiles.find(t => t.url === broodUrl) ?? {
        rank: 0
    })
    NumberAnimation {
        id: unfold
        target: cluster
        property: "bloom"
        from: 0
        to: 1
        duration: 900
    }
    // The one bubble under the cursor.
    property Item grabbed: null

    property real camX: chosen.x
    property real camY: chosen.y
    property real halfWidth: inner.length ? innerPack.w * 1.1 : packed.w + 0.27
    property real halfHeight: inner.length ? innerPack.h * 1.1 : packed.h + 0.27
    readonly property real unit: Math.max(0, Math.min((stage.width / 2 - 8) / halfWidth, (stage.height / 2 - 8) / halfHeight, Math.min(stage.width, stage.height) * 0.16))
    // Spreads the bubbles over whichever direction has room left.
    readonly property real stretchX: Math.max(1, Math.min(1.8, (stage.width / 2 - 8) / Math.max(1, unit * halfWidth)))
    readonly property real stretchY: Math.max(1, Math.min(1.8, (stage.height / 2 - 8) / Math.max(1, unit * halfHeight)))

    // Coarse, so resizing scales the bubbles and only rarely rearranges them.
    function steps(across) {
        return Math.max(0.5, Math.min(2.5, Math.round(across / Math.max(1, height) * 2) / 2));
    }
    function nodeOf(url) {
        return (url && packed.nodes[tiles.findIndex(t => t.url === url)]) || {
            x: 0,
            y: 0,
            r: 0
        };
    }
    // Pushes a bubble outwards until the focused one and its contents have room.
    function spot(node) {
        const [dx, dy] = [node.x - chosen.x, node.y - chosen.y];
        const d = Math.hypot(dx, dy);
        if (!focusUrl || !d)
            return node;
        const [w, h] = inner.length ? [innerPack.w, innerPack.h] : [Space.HUB, Space.HUB];
        const push = 1 / Math.hypot(dx / d / w, dy / d / h) - chosen.r;
        return {
            x: node.x + dx / d * push,
            y: node.y + dy / d * push
        };
    }
    function screenX(x) {
        return stage.width / 2 + (x - camX) * unit * stretchX;
    }
    function screenY(y) {
        return stage.height / 2 + (y - camY) * unit * stretchY;
    }

    // Keeps the last item on show while the panel slides away.
    property var detail: null
    onPickedChanged: if (picked)
        detail = picked
    Component.onCompleted: if (picked)
        detail = picked
    property real reveal: picked ? 1 : 0
    clip: true

    component Glide: NumberAnimation {
        duration: 400
        easing.type: Easing.InOutCubic
    }
    // Bubbles burst out of the hub on every new set, and when the view opens.
    property real burst: 1
    NumberAnimation {
        id: enter
        target: cluster
        property: "burst"
        from: 0
        to: 1
        duration: 1200
    }
    onTilesChanged: enter.restart()
    onVisibleChanged: if (visible)
        enter.restart()
    // Clock for the wiggle.
    property real time: 0
    // Where the cursor is, -1 to 1 from the middle.
    property real lookX: 0
    property real lookY: 0
    // Parallax: the scene shifts against the cursor. Hub-sized bubbles move with
    // the camera, lighter ones up to 2.2 times as far.
    function drift(look, r) {
        return -look * unit * 0.12 * (1 + 1.5 * (1 - r));
    }
    FrameAnimation {
        running: cluster.visible && cluster.tiles.length > 0
        onTriggered: {
            // A long stall must not blow up the springs.
            const dt = Math.min(0.032, frameTime);
            cluster.time += dt;
            // Eases towards the cursor at any frame rate, and back to the middle when it leaves.
            const ease = 1 - Math.exp(-5 * dt);
            const at = cursor.point.position;
            cluster.lookX += ((cursor.hovered ? at.x / stage.width * 2 - 1 : 0) - cluster.lookX) * ease;
            cluster.lookY += ((cursor.hovered ? at.y / stage.height * 2 - 1 : 0) - cluster.lookY) * ease;
            cluster.tick(dt);
        }
    }
    Behavior on camX {
        Glide {}
    }
    Behavior on camY {
        Glide {}
    }
    Behavior on halfWidth {
        Glide {}
    }
    Behavior on halfHeight {
        Glide {}
    }
    Behavior on reveal {
        Glide {}
    }

    // Growth of one bubble, 0 to 1 with a little overshoot, after a random delay.
    readonly property real salt: Math.random() * 100
    function grown(progress, index) {
        const noise = Math.sin((index + 1) * 12.9898 + salt) * 43758.5453;
        const t = Math.max(0, Math.min(1, (progress - (noise - Math.floor(noise)) * 0.5) / 0.5)) - 1;
        return 1 + 2.7 * t ** 3 + 1.7 * t ** 2;
    }
    function tint(tile) {
        return Theme.chartColors[tile.rank % Theme.chartColors.length];
    }
    function bytes(size) {
        return Qt.locale().formattedDataSize(size, 1, Locale.DataSizeTraditionalFormat);
    }
    function percent(size) {
        return (size / Math.max(1, total) * 100).toFixed(1) + "%";
    }

    component Ink: Label {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        elide: Text.ElideMiddle
        color: Theme.folderGlyph
    }

    Item {
        id: stage
        width: cluster.width - (panel.width + 8) * cluster.reveal
        height: cluster.height

        HoverHandler {
            id: cursor
        }
        Label {
            anchors.centerIn: parent
            visible: !cluster.tiles.length
            text: cluster.emptyText
            color: Theme.surfaceVariantText
            font.pixelSize: Theme.type.labelLarge
        }
        Repeater {
            model: cluster.tiles.length ? 4 : 0
            Rectangle {
                required property int index
                anchors.centerIn: parent
                width: 2 * cluster.unit * (1.6 + index * 1.3)
                height: width
                radius: width / 2
                color: "transparent"
                border.color: Qt.alpha(Theme.outlineVariant, 0.5 - index * 0.1)
            }
        }
        // The hub's own place, which moves aside like any bubble.
        QtObject {
            id: home
            readonly property var place: cluster.spot({
                x: 0,
                y: 0
            })
            property real nodeX: place.x
            property real nodeY: place.y
            Behavior on nodeX {
                Glide {}
            }
            Behavior on nodeY {
                Glide {}
            }
        }
        Repeater {
            model: cluster.brood
            Link {
                required property var modelData
                required property int index
                readonly property var node: cluster.broodPack.nodes[index] ?? cluster.broodHome
                fromX: cluster.screenX(cluster.broodHome.x) + cluster.drift(cluster.lookX, Space.HUB)
                fromY: cluster.screenY(cluster.broodHome.y) + cluster.drift(cluster.lookY, Space.HUB)
                readonly property real grow: cluster.grown(cluster.bloom, index) * cluster.fold
                toX: cluster.screenX(cluster.broodHome.x + node.x * grow) + cluster.drift(cluster.lookX, node.r)
                toY: cluster.screenY(cluster.broodHome.y + node.y * grow) + cluster.drift(cluster.lookY, node.r)
                color: Qt.alpha(cluster.broodTint, 0.6)
                opacity: Math.max(0, Math.min(1, grow))
            }
        }
        Repeater {
            model: cluster.tiles
            Bubble {
                id: bubble
                required property int index
                readonly property var node: cluster.packed.nodes[index] ?? cluster.nodeOf("")
                readonly property var place: cluster.spot(node)
                active: !!modelData.url && cluster.focusUrl === modelData.url
                whole: cluster.total
                nodeX: place.x
                nodeY: place.y
                nodeR: active ? Space.HUB : node.r
                born: cluster.grown(cluster.burst, index)
                originX: home.nodeX
                originY: home.nodeY
                seed: index
                opacity: cluster.focusUrl && !active ? 0.15 : 1
                onClicked: if (modelData.url)
                    cluster.toggle(modelData.url)
                HoverHandler {
                    cursorShape: bubble.modelData.url ? Qt.PointingHandCursor : Qt.ArrowCursor
                }
                Behavior on nodeX {
                    Glide {}
                }
                Behavior on nodeY {
                    Glide {}
                }
                Behavior on nodeR {
                    Glide {}
                }
            }
        }
        Rectangle {
            id: hub
            visible: cluster.tiles.length > 0
            width: 2 * Space.HUB * cluster.unit
            height: width
            x: cluster.screenX(home.nodeX) - width / 2 + cluster.drift(cluster.lookX, Space.HUB)
            y: cluster.screenY(home.nodeY) - height / 2 + cluster.drift(cluster.lookY, Space.HUB)
            radius: width / 2
            opacity: cluster.focusUrl ? 0.15 : 1
            Behavior on opacity {
                Glide {}
            }
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Theme.primary
                }
                GradientStop {
                    position: 1
                    color: Theme.tertiary
                }
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: Math.max(3, hub.width * 0.06)
                radius: width / 2
                color: Theme.surfaceContainer
                Column {
                    anchors.centerIn: parent
                    width: parent.width * 0.84
                    Ink {
                        text: cluster.folder
                        color: Theme.surfaceText
                        font.pixelSize: hub.width >= 96 ? Theme.type.titleMedium : Theme.type.labelMedium
                        font.weight: Font.DemiBold
                    }
                    Ink {
                        text: cluster.bytes(cluster.total)
                        color: Theme.primary
                        elide: Text.ElideRight
                        font.pixelSize: hub.width >= 96 ? Theme.type.labelLarge : 8
                    }
                }
            }
        }
        // Contents of the focused folder grow out of its bubble.
        Repeater {
            model: cluster.brood
            Bubble {
                required property int index
                readonly property var node: cluster.broodPack.nodes[index] ?? cluster.nodeOf("")
                enabled: cluster.inner.length > 0
                whole: cluster.detail?.size ?? 0
                nodeX: cluster.broodHome.x + node.x
                nodeY: cluster.broodHome.y + node.y
                nodeR: node.r
                tint: cluster.broodTint
                born: cluster.grown(cluster.bloom, index) * cluster.fold
                originX: cluster.broodHome.x
                originY: cluster.broodHome.y
                opacity: Math.max(0, Math.min(1, born * 3))
                seed: index + 0.5
            }
        }
    }

    component Link: Rectangle {
        required property real fromX
        required property real fromY
        required property real toX
        required property real toY
        x: fromX
        y: fromY
        width: Math.hypot(toX - fromX, toY - fromY)
        height: 1
        transformOrigin: Item.TopLeft
        rotation: Math.atan2(toY - fromY, toX - fromX) * 180 / Math.PI
        Behavior on opacity {
            Glide {}
        }
    }
    component Bubble: AbstractButton {
        id: ball
        required property var modelData
        // Size that this bubble's percentage refers to.
        required property real whole
        required property real nodeX
        required property real nodeY
        required property real nodeR
        property bool active: false
        property real born: 1
        property real originX: 0
        property real originY: 0
        property real seed: 0
        readonly property real restX: cluster.screenX(originX + (nodeX - originX) * born) + cluster.drift(cluster.lookX, nodeR)
        readonly property real restY: cluster.screenY(originY + (nodeY - originY) * born) + cluster.drift(cluster.lookY, nodeR)
        // 0 far from the cursor, 1 on the bubble. Measured from the resting spot, so the pull cannot feed itself.
        readonly property real awayX: cursor.point.position.x - restX
        readonly property real awayY: cursor.point.position.y - restY
        // Distance from the cursor to the resting circle, negative inside.
        readonly property real gap: cursor.hovered && enabled ? Math.hypot(awayX, awayY) - width / 2 : 9999
        readonly property real near: Math.max(0, Math.min(1, 1 - gap / 96))
        readonly property real swell: Math.min(0.25, 20 / Math.max(1, width))
        // Grabs just outside the resting rim, lets go only past the grown and pulled one. A single limit would flicker there.
        readonly property bool held: cluster.grabbed === ball
        onGapChanged: {
            // The magnet draws the rim out to meet the cursor. Small layouts have less room for that.
            if (gap < Math.min(10, cluster.unit * 0.1))
                cluster.grabbed = ball;
            else if (held && gap > 14 + swell * width / 2)
                cluster.grabbed = null;
        }
        // Full pull at the rim, easing to none at the middle.
        readonly property real drag: near * 14 / Math.max(1, width / 2, Math.hypot(awayX, awayY))
        // Stepped by hand: the target moves every frame, which would keep restarting a SpringAnimation.
        property real pullX: 0
        property real pullY: 0
        property real speedX: 0
        property real speedY: 0
        Connections {
            target: cluster
            function onTick(dt) {
                ball.speedX += ((ball.awayX * ball.drag - ball.pullX) * 120 - ball.speedX * 11) * dt;
                ball.speedY += ((ball.awayY * ball.drag - ball.pullY) * 120 - ball.speedY * 11) * dt;
                ball.pullX += ball.speedX * dt;
                ball.pullY += ball.speedY * dt;
            }
        }
        // A slow float everywhere, stronger near the cursor. The centred or hovered bubble holds still.
        property real calm: active || held ? 0 : 1
        Behavior on calm {
            Glide {}
        }
        readonly property real sway: calm * (2 + 3 * near)
        property color tint: cluster.tint(modelData)
        readonly property string title: modelData.url ? modelData.name : qsTr("%1 more items").arg(modelData.rest)
        width: Math.max(0, 2 * nodeR * born * cluster.unit)
        height: width
        x: restX - width / 2 + pullX + sway * Math.sin(cluster.time * 1.3 + seed * 2.4)
        y: restY - height / 2 + pullY + sway * Math.cos(cluster.time * 1.7 + seed * 1.9)
        z: held ? 1 : 0
        // Snaps up under the cursor; small bubbles grow proportionally more.
        scale: held ? 1 + swell : 1
        // A spring keeps its speed when interrupted, an eased animation would restart.
        Behavior on scale {
            SpringAnimation {
                spring: 4
                damping: 0.22
                epsilon: 0.001
            }
        }
        // Corners of the square belong to the neighbours.
        containmentMask: QtObject {
            function contains(point: point): bool {
                const r = ball.width / 2;
                return Math.hypot(point.x - r, point.y - r) <= r;
            }
        }
        hoverEnabled: true
        padding: 0
        text: title + "\n" + cluster.bytes(modelData.size) + " · " + (modelData.size / Math.max(1, whole) * 100).toFixed(1) + "%"
        Accessible.name: title + ", " + cluster.bytes(modelData.size)
        Behavior on opacity {
            Glide {}
        }
        Global.PressFeedback {
            control: ball
            pressedScale: 0.94
        }
        Global.HoverTip {
            visible: ball.held
        }
        background: Rectangle {
            radius: width / 2
            border.width: ball.active || ball.visualFocus ? 2 : 1
            border.color: ball.active || ball.held || ball.visualFocus ? Theme.folderGlyph : Qt.lighter(ball.tint, 1.4)
            Behavior on border.color {
                ColorAnimation {
                    duration: 400
                }
            }
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Qt.darker(ball.tint, 1.5)
                }
                GradientStop {
                    position: 1
                    color: Qt.darker(ball.tint, 3.2)
                }
            }
        }
        contentItem: Item {
            Column {
                anchors.centerIn: parent
                width: parent.width * 0.8
                spacing: 2
                Impl.ColorImage {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: ball.width >= 20
                    source: "../../assets/icons/" + (!ball.modelData.url ? "layers" : ball.modelData.dir ? "folder" : "file") + ".svg"
                    sourceSize: ball.width >= 96 ? Qt.size(24, 24) : ball.width >= 32 ? Qt.size(16, 16) : Qt.size(12, 12)
                    color: Theme.folderGlyph
                }
                Ink {
                    visible: ball.width >= 56
                    text: ball.title
                    font.pixelSize: ball.width >= 96 ? Theme.type.labelLarge : Theme.type.labelMedium
                    font.weight: Font.DemiBold
                }
                Ink {
                    visible: ball.width >= 80
                    text: cluster.bytes(ball.modelData.size)
                    font.pixelSize: Theme.type.labelMedium
                }
            }
        }
    }

    component Fact: ColumnLayout {
        id: fact
        required property string name
        required property string value
        Layout.fillWidth: true
        spacing: 0
        Label {
            text: fact.name
            font.pixelSize: Theme.type.labelMedium
            color: Theme.surfaceVariantText
        }
        Label {
            Layout.fillWidth: true
            text: fact.value
            textFormat: Text.PlainText
            wrapMode: Text.WrapAnywhere
            maximumLineCount: 4
            elide: Text.ElideRight
            font.pixelSize: Theme.type.labelLarge
        }
    }

    Global.CardPane {
        id: panel
        width: Math.min(264, cluster.width * 0.44)
        height: cluster.height
        x: cluster.width - width * cluster.reveal
        visible: cluster.reveal > 0
        opacity: cluster.reveal
        padding: 12
        Material.background: Theme.surfaceContainerHigh
        Material.roundedScale: Material.LargeScale
        Material.elevation: 0

        Flickable {
            id: facts
            anchors.fill: parent
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentHeight: column.implicitHeight
            ScrollBar.vertical: Global.ScrollThumb {}
            ColumnLayout {
                id: column
                width: facts.width
                spacing: 12
                RowLayout {
                    spacing: 8
                    Rectangle {
                        Layout.preferredWidth: 8
                        Layout.preferredHeight: 8
                        radius: 2
                        color: cluster.detail ? cluster.tint(cluster.detail) : "transparent"
                    }
                    Label {
                        Layout.fillWidth: true
                        text: cluster.detail?.name ?? ""
                        textFormat: Text.PlainText
                        elide: Text.ElideMiddle
                        color: Theme.cardTitle
                        font.pixelSize: Theme.type.titleMedium
                        font.weight: Font.DemiBold
                    }
                    Global.ActionToolButton {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        icon.width: 16
                        icon.height: 16
                        text: qsTr("Close details")
                        icon.source: "../../assets/icons/x.svg"
                        onClicked: if (cluster.picked)
                            cluster.toggle(cluster.picked.url)
                        Global.HoverTip {}
                    }
                }
                Label {
                    text: cluster.bytes(cluster.detail?.size ?? 0)
                    font.pixelSize: Theme.type.headlineMedium
                }
                ShareBar {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 20
                    value: (cluster.detail?.size ?? 0) / Math.max(1, cluster.total)
                    tint: cluster.detail ? cluster.tint(cluster.detail) : Theme.primary
                }
                Fact {
                    name: qsTr("Share of %1").arg(cluster.folder)
                    value: cluster.percent(cluster.detail?.size ?? 0)
                }
                Fact {
                    name: qsTr("Rank by size")
                    value: "#" + ((cluster.detail?.rank ?? 0) + 1)
                }
                Fact {
                    name: qsTr("Type")
                    value: cluster.detail?.dir ? qsTr("Folder") : cluster.detail?.ext ? qsTr("%1 file").arg(cluster.detail.ext.toUpperCase()) : qsTr("File")
                }
                Fact {
                    readonly property var report: cluster.reports[cluster.detail?.url ?? ""] ?? null
                    visible: !!cluster.detail?.dir
                    name: qsTr("Contains")
                    value: !report ? qsTr("Measuring folder…") : report.items.length || !report.error ? qsTr("%1 items").arg(report.items.length) : report.error
                }
                Fact {
                    name: qsTr("Location")
                    value: Neat.displayPath(cluster.detail?.url ?? "")
                }
            }
        }
    }
}
