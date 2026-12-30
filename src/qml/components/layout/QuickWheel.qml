pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import fartools
import "../global" as Global
import "../../composables"
import "../../utils/Formats.js" as Formats
import "../../utils/Wheel.js" as Wheel

Window {
    id: popup
    property bool layerSurface: false
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    title: qsTr("%1 Quick Wheel").arg(Qt.application.displayName)
    // The transparent layer positions the dial in output-local coordinates.
    readonly property var output: layerSurface ? selection.cursor : null
    readonly property int preferredWidth: output ? Math.floor(output.width) : 928
    readonly property int preferredHeight: output ? Math.floor(output.height) : 560
    minimumWidth: preferredWidth
    maximumWidth: preferredWidth
    minimumHeight: preferredHeight
    maximumHeight: preferredHeight
    width: preferredWidth
    height: preferredHeight
    color: "transparent"
    Material.theme: Theme.dark ? Material.Dark : Material.Light
    Material.foreground: Theme.surfaceText
    Material.accent: Theme.primary

    property var selection: ({
            kind: 'empty',
            count: 0,
            ext: ''
        })
    readonly property bool singleFile: selection.kind === 'files' && selection.count === 1
    readonly property var targets: Formats.targets(selection.ext)
    readonly property var items: Wheel.features(selection, targets)
    readonly property real step: 360 / Math.max(1, items.length)
    property int current: 0
    property int turns: 0
    property bool pinned: false
    readonly property string feature: items[current] ?? ''
    readonly property string side: Wheel.fitSide(Wheel.menuSide(current, turns, items.length), rail.cx, rail.cy, stage.width, stage.height)
    readonly property bool horizontal: side === 'top' || side === 'bottom'
    property bool engaged: false
    readonly property var actions: {
        switch (feature) {
        case 'neat':
            return [qsTr("Group by category"), qsTr("Group by extension")];
        case 'sync':
            return [qsTr("Compare folders"), qsTr("Open as explorer")];
        case 'hunt':
            return [qsTr("Find duplicate files"), qsTr("Find duplicate photos")];
        case 'alter':
            return [qsTr("Bulk rename")];
        case 'space':
            return [selection.count > 1 ? qsTr("Analyze selection") : qsTr("Analyze folder")];
        case 'dice':
            return [qsTr("Pick a random file")];
        case 'swap':
            return targets.length ? targets.map(t => qsTr("Convert to %1").arg(t)) : [qsTr("Convert files")];
        default:
            return [];
        }
    }
    signal launch(var intent)
    property var pending: null
    property bool choosing: false // the Copy or Move dialog covers the wheel
    function run(index, method) {
        if (pending || !feature)
            return;
        if (feature === "neat" && !singleFile && selection.count) {
            method = method ?? Neat.settings.wheelMethod;
            if (method !== "copy" && method !== "move") {
                choosing = true;
                methodDialog.choose(index);
                return;
            }
        }
        pending = {
            feature: singleFile ? "swap" : feature,
            action: singleFile ? feature : feature === "swap" ? targets[index] : feature === "neat" ? ["category", "extension"][index] : index,
            moving: method === "move"
        };
        if (!QuickTools.verify(selection.id))
            present({kind: "error", ext: "", error: qsTr("Selection queue is busy. Try again.")});
    }
    Connections {
        target: QuickTools
        function onVerified(id, json) {
            if (!popup.visible || !popup.pending || popup.selection.id !== id)
                return;
            const input = JSON.parse(json);
            if (input.error) {
                popup.present(input);
                return;
            }
            const intent = Object.assign(input, popup.pending);
            popup.hide();
            popup.launch(intent);
        }
    }
    function present(input) {
        pending = null;
        choosing = false;
        methodDialog.close();
        hoverDelay.stop();
        pinned = false;
        current = 0;
        turns = 0;
        scrollIdle.stop();
        selection = input ?? {
            kind: 'empty',
            count: 0,
            ext: ''
        };
        dismiss.stop();
        engaged = false;
        show();
        if (!layerSurface) {
            raise();
            requestActivate();
            QuickTools.placeAtCursor(title);
        }
        reveal.restart();
        for (let i = 0; i < slices.count; ++i)
            (slices.itemAt(i) as Global.RadialSlice)?.replay();
    }
    function rotateBy(delta) {
        if (items.length < 2 || choosing)
            return;
        pinned = false;
        engaged = true;
        hoverDelay.stop();
        turns -= delta;
        current = Wheel.wrap(current + delta, items.length);
    }
    function choose(index) {
        hoverDelay.stop();
        current = index;
        engaged = true;
        if (singleFile)
            run(index);
        else
            pinned = true;
    }
    // Focus-follows-mouse can cross a click-through gap on the way to a pill.
    Timer {
        id: dismiss
        onTriggered: if (!popup.active)
            popup.hide()
    }
    onActiveChanged: {
        if (active)
            dismiss.stop();
        else if (visible && layerSurface) {
            dismiss.interval = reveal.running ? 1000 : 240;
            dismiss.restart();
        } else if (visible)
            hide();
    }
    onClosing: close => {
        close.accepted = false;
        hide();
    }
    Shortcut {
        sequence: "Escape"
        onActivated: popup.hide()
    }
    Shortcut {
        sequence: "Alt+\u0060"
        onActivated: popup.hide()
    }
    Shortcut {
        sequences: ["Down", "Right"]
        onActivated: popup.rotateBy(1)
    }
    Shortcut {
        sequences: ["Up", "Left"]
        onActivated: popup.rotateBy(-1)
    }
    // Crossing another slice on the way to a submenu should not replace it.
    Timer {
        id: hoverDelay
        property int candidate: -1
        interval: 140
        onTriggered: {
            popup.current = candidate;
            popup.engaged = true;
        }
    }

    Item {
        id: stage
        anchors.fill: parent
        opacity: popup.choosing ? 0 : 1
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: 200
            }
        }
        NumberAnimation {
            id: reveal
            target: hub
            property: "scale"
            from: 0
            to: 1
            duration: 350
            easing.type: Easing.InOutCubic
        }
        HoverHandler {
            id: tracker
            blocking: false
            readonly property real heading: Math.atan2(point.position.y - dial.y - dial.center, point.position.x - dial.x - dial.center) * 180 / Math.PI
        }
        Timer {
            id: scrollIdle
            property var state: null
            interval: 180
        }
        WheelHandler {
            target: null
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const next = Wheel.scroll(event.angleDelta.y, event.pixelDelta.y, scrollIdle.running ? scrollIdle.state : null);
                if (!next)
                    return;
                scrollIdle.state = next;
                scrollIdle.restart();
                if (next.steps)
                    popup.rotateBy(next.steps);
                event.accepted = true;
            }
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: popup.hide()
        }
        Item {
            id: dial
            objectName: "wheelHitArea"
            width: 400
            height: width
            readonly property real center: width / 2
            readonly property real inner: 48
            readonly property real outer: 176
            readonly property real push: 12
            readonly property real gap: 8
            readonly property real marginX: Math.min(stage.width / 2, 208)
            readonly property real marginY: Math.min(stage.height / 2, 208)
            x: (popup.output ? Math.max(marginX, Math.min(popup.output.x, stage.width - marginX)) : stage.width / 2) - center
            y: (popup.output ? Math.max(marginY, Math.min(popup.output.y, stage.height - marginY)) : stage.height / 2) - center

            Item {
                id: rotor
                anchors.fill: parent
                rotation: popup.turns * popup.step
                Behavior on rotation {
                    enabled: popup.visible
                    NumberAnimation {
                        id: spin
                        duration: 400
                        easing.type: Easing.OutCubic
                    }
                }
                Repeater {
                    id: slices
                    model: popup.items
                    Global.RadialSlice {
                        id: sector
                        required property string modelData
                        count: popup.items.length
                        outer: dial.outer
                        inner: dial.inner
                        gap: dial.gap
                        push: dial.push
                        highlighted: popup.engaged && index === popup.current
                        activeColor: Theme.primaryContainer
                        glass: true
                        showRim: true
                        Item {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: Math.sin(sector.angle) * sector.distance
                            anchors.verticalCenterOffset: -Math.cos(sector.angle) * sector.distance
                            width: popup.items.length > 5 ? 64 : 72
                            height: 60
                            rotation: -rotor.rotation
                            scale: sector.highlighted ? 1.08 : 1
                            Behavior on scale {
                                NumberAnimation {
                                    duration: 400
                                    easing.type: Easing.OutBack
                                }
                            }
                            FeatureLogo {
                                anchors.fill: parent
                                visible: sector.modelData === sector.modelData.toLowerCase()
                                feature: visible ? sector.modelData : ""
                                Accessible.name: sector.modelData
                            }
                            Label {
                                anchors.centerIn: parent
                                visible: popup.singleFile
                                text: sector.modelData
                                font.pixelSize: Theme.type.titleMedium
                                font.bold: true
                                color: sector.highlighted ? Theme.primaryContainerText : Theme.surfaceText
                            }
                        }
                    }
                }
            }
            MouseArea {
                id: pointer
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                function sectorAt(x, y) {
                    return Wheel.sectorAt(x - dial.center, y - dial.center, rotor.rotation, popup.items.length, dial.inner, dial.outer + dial.push, dial.gap);
                }
                onPositionChanged: mouse => {
                    const index = sectorAt(mouse.x, mouse.y);
                    if (index < 0 || popup.pinned || spin.running || (index === popup.current && popup.engaged)) {
                        hoverDelay.stop();
                    } else if (index !== hoverDelay.candidate || !hoverDelay.running) {
                        hoverDelay.candidate = index;
                        hoverDelay.restart();
                    }
                }
                onClicked: mouse => {
                    const index = sectorAt(mouse.x, mouse.y);
                    if (index >= 0)
                        popup.choose(index);
                    else
                        popup.hide();
                }
                onExited: hoverDelay.stop()
            }
            // A radial falloff avoids a rectangular shadow around the close target.
            Canvas {
                anchors.centerIn: hub
                width: 112
                height: width
                opacity: hub.hovered ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: 400
                    }
                }
                readonly property color glow: hub.accent
                onGlowChanged: requestPaint()
                onPaint: {
                    const ctx = getContext('2d');
                    ctx.reset();
                    const r = width / 2;
                    const gradient = ctx.createRadialGradient(r, r, hub.width / 2, r, r, r);
                    gradient.addColorStop(0, Qt.alpha(glow, 0.30));
                    gradient.addColorStop(0.48, Qt.alpha(glow, 0.07));
                    gradient.addColorStop(1, Qt.alpha(glow, 0));
                    ctx.fillStyle = gradient;
                    ctx.fillRect(0, 0, width, height);
                }
            }
            Global.ActionToolButton {
                id: hub
                readonly property color accent: Theme.error
                anchors.centerIn: parent
                width: 72
                height: width
                hoverEnabled: true
                text: qsTr("Dismiss")
                containmentMask: QtObject {
                    function contains(point: point): bool {
                        return Math.hypot(point.x - hub.width / 2, point.y - hub.height / 2) <= hub.width / 2;
                    }
                }
                icon.source: hovered ? "../../assets/icons/x.svg" : "../../assets/icons/arrow-right.svg"
                icon.width: 28
                icon.height: 28
                icon.color: hovered ? accent : Theme.surfaceText
                Binding {
                    target: hub.contentItem
                    property: "rotation"
                    value: hub.hovered ? 0 : tracker.heading
                }
                background: Rectangle {
                    radius: width / 2
                    color: hub.hovered ? Qt.tint(Theme.surfaceContainerLow, Qt.alpha(hub.accent, 0.14)) : drop.containsDrag ? Theme.primaryContainer : Theme.surfaceContainerLow
                    border.width: 2
                    border.color: hub.hovered ? hub.accent : Theme.primary
                    Behavior on color {
                        ColorAnimation {
                            duration: 400
                        }
                    }
                    Behavior on border.color {
                        ColorAnimation {
                            duration: 400
                        }
                    }
                }
                onHoveredChanged: if (hovered) {
                    hoverDelay.stop();
                    popup.pinned = false;
                    popup.engaged = false;
                }
                onClicked: popup.hide()
            }
        }
        Grid {
            id: rail
            visible: popup.engaged && popup.actions.length > 0 && !popup.pending
            columns: popup.horizontal ? Math.max(1, popup.actions.length) : 1
            spacing: 8
            readonly property real cx: dial.x + dial.center
            readonly property real cy: dial.y + dial.center
            x: popup.horizontal ? Math.max(8, Math.min(cx - width / 2, stage.width - width - 8)) : popup.side === 'right' ? cx + 204 : cx - 204 - width
            y: !popup.horizontal ? cy - height / 2 : popup.side === 'bottom' ? cy + 204 : cy - 204 - height
            Repeater {
                model: rail.visible ? popup.actions : []
                ItemDelegate {
                    id: action
                    objectName: "wheelHitArea"
                    required property string modelData
                    required property int index
                    width: popup.horizontal ? Math.min(implicitWidth + 12, (stage.width - 48) / Math.max(1, popup.actions.length)) : 244
                    height: 48
                    text: modelData
                    font.pixelSize: Theme.type.labelLarge
                    icon.source: "../../assets/icons/arrow-right.svg"
                    icon.color: Theme.primary
                    icon.width: 16
                    icon.height: 16
                    background: Global.RoundedState {
                        control: action
                        radius: Theme.pill(height)
                        color: Theme.surfaceContainerHigh
                    }
                    Global.PressFeedback {
                        control: action
                        pressedScale: 0.94
                    }
                    onClicked: popup.run(index)
                    opacity: 0
                    SequentialAnimation {
                        running: true
                        PauseAnimation {
                            duration: action.index * 50
                        }
                        ParallelAnimation {
                            NumberAnimation {
                                target: action
                                property: "opacity"
                                from: 0
                                to: 1
                                duration: 200
                            }
                            NumberAnimation {
                                target: action
                                property: "scale"
                                from: 0.9
                                to: 1
                                duration: 400
                                easing.type: Easing.OutBack
                            }
                        }
                    }
                }
            }
        }
        Label {
            objectName: "wheelHitArea"
            anchors.horizontalCenter: dial.horizontalCenter
            anchors.top: dial.bottom
            anchors.topMargin: Math.min(0, stage.height - dial.y - dial.height - height - 8)
            visible: !popup.items.length
            width: Math.min(implicitWidth, 400)
            padding: 12
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            color: Theme.surfaceText
            font.pixelSize: Theme.type.labelMedium
            text: popup.selection.error || qsTr("No conversions for this file type.")
            background: Rectangle {
                radius: Theme.radius(16)
                color: Theme.surfaceContainer
            }
        }
        DropArea {
            id: drop
            anchors.fill: parent
            keys: ["text/uri-list"]
            onDropped: event => {
                const urls = [];
                for (let i = 0; i < event.urls.length; ++i)
                    urls.push(event.urls[i].toString());
                QuickTools.selectUrls(JSON.stringify(urls));
                event.accept(Qt.CopyAction);
            }
        }
    }
    // The overlay is click-through outside its hit areas; a modal takes all of it.
    Item {
        objectName: "wheelHitArea"
        anchors.fill: parent
        visible: popup.choosing
    }
    GroupMethodDialog {
        id: methodDialog
        // The frameless fallback is a small window: dimming it would draw a box.
        dim: popup.layerSurface
        anchors.centerIn: undefined
        margins: 16
        x: dial.x + dial.center - width / 2
        y: dial.y + dial.center - height / 2
        count: popup.selection.count
        folders: popup.selection.kind !== "files"
        onChosen: (index, method) => popup.run(index, method)
        // Every way of dismissing it; after Copy or Move the wheel closes instead.
        onClosed: if (!popup.pending)
            popup.choosing = false
    }
}
