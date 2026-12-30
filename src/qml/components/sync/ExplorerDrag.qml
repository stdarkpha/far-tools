pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../composables"
import "../../utils"
import "../global" as Global

Item {
    id: drag
    required property var surface
    required property var entries
    required property var selected
    required property int columns
    required property real cellWidth
    required property real cellHeight
    signal selectBox(var paths)
    signal moveRequested(var paths, var target)
    property var moving: new Set()
    property var targetFolder: null
    property var initialSelection: null
    property point origin
    property point pointer
    property var sourceEntry: null
    readonly property bool dragging: initialSelection !== null || sourceEntry !== null

    function begin() {
        const start = gesture.centroid.pressPosition;
        origin = Qt.point(start.x + surface.contentX, start.y + surface.contentY);
        const index = surface.indexAt(origin.x, origin.y);
        const entry = entries[index];
        const modifiers = gesture.centroid.modifiers;
        const additive = modifiers & (Qt.ControlModifier | Qt.MetaModifier);
        if (!entry || additive || (modifiers & Qt.ShiftModifier)) {
            initialSelection = additive ? new Set(selected) : new Set();
        } else {
            sourceEntry = entry;
            moving = selected.has(entry.path) ? new Set(selected) : new Set([entry.path]);
            selectBox(moving);
        }
        updatePointer();
    }
    function updatePointer() {
        if (!dragging)
            return;
        const pos = gesture.centroid.position;
        pointer = surface.mapToItem(drag, pos.x, pos.y);
        const x = pos.x + surface.contentX;
        const y = pos.y + surface.contentY;
        if (sourceEntry) {
            const entry = surface.contains(pos) && drag.contains(pointer) ? entries[surface.indexAt(x, y)] : null;
            targetFolder = entry?.dir && !moving.has(entry.path) ? entry : null;
            return;
        }
        const paths = new Set(initialSelection);
        const first = Math.max(0, Math.floor(Math.min(origin.y, y) / cellHeight));
        const last = Math.min(Math.ceil(entries.length / columns) - 1, Math.floor(Math.max(origin.y, y) / cellHeight));
        const left = Math.max(0, Math.floor(Math.min(origin.x, x) / cellWidth));
        const right = Math.min(columns - 1, Math.floor(Math.max(origin.x, x) / cellWidth));
        for (let r = first; r <= last; ++r) {
            for (let c = left; c <= right; ++c) {
                const entry = entries[r * columns + c];
                if (entry)
                    paths.add(entry.path);
            }
        }
        selectBox(paths);
    }
    function finish(commit) {
        const target = targetFolder;
        const paths = Array.from(moving);
        moving = new Set();
        sourceEntry = null;
        targetFolder = null;
        initialSelection = null;
        if (commit && target && paths.length)
            moveRequested(paths, target);
    }
    DragHandler {
        id: gesture
        parent: drag.surface
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        acceptedButtons: Qt.LeftButton
        onActiveChanged: if (active)
            drag.begin()
        onActiveTranslationChanged: if (active)
            drag.updatePointer()
        onGrabChanged: (transition, point) => {
            if (transition === PointerDevice.UngrabExclusive)
                drag.finish(true);
            else if (transition === PointerDevice.CancelGrabExclusive)
                drag.finish(false);
        }
    }
    Shortcut {
        sequence: 'Escape'
        enabled: drag.dragging
        onActivated: drag.finish(false)
    }
    Timer {
        interval: 24
        repeat: true
        running: drag.dragging
        onTriggered: {
            const surface = drag.surface;
            const y = gesture.centroid.position.y;
            const step = y < 24 ? -16 : y > surface.height - 24 ? 16 : 0;
            if (!step)
                return;
            const next = Math.max(0, Math.min(surface.contentHeight - surface.height, surface.contentY + step));
            if (next !== surface.contentY) {
                surface.contentY = next;
                drag.updatePointer();
            }
        }
    }
    Rectangle {
        visible: drag.initialSelection !== null
        readonly property point start: drag.surface.mapToItem(drag, drag.origin.x - drag.surface.contentX, drag.origin.y - drag.surface.contentY)
        x: Math.min(start.x, drag.pointer.x)
        y: Math.min(start.y, drag.pointer.y)
        width: Math.abs(start.x - drag.pointer.x)
        height: Math.abs(start.y - drag.pointer.y)
        color: Qt.alpha(Theme.primary, 0.14)
        border.color: Theme.primary
        radius: 4
    }
    Rectangle {
        visible: !!drag.sourceEntry
        x: Math.min(drag.width - width, drag.pointer.x + 16)
        y: Math.min(drag.height - height, drag.pointer.y + 16)
        width: label.implicitWidth + 60
        height: 44
        radius: Theme.radius(16)
        opacity: 0.94
        color: Theme.primaryContainer
        Repeater {
            model: Math.min(3, drag.moving.size)
            Global.FileIcon {
                required property int index
                x: 8 + index * 4
                y: 8
                width: 24
                height: 28
                rotation: (index - 1) * 10
                icon: '../../assets/icons/file.svg'
            }
        }
        Label {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            x: 44
            textFormat: Text.PlainText
            text: qsTr('%1 selected').arg(Utils.compactCount(drag.moving.size))
            color: Theme.primaryContainerText
            font.pixelSize: Theme.type.labelLarge
        }
    }
}
