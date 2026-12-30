pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

DropArea {
    id: chooser
    required property var categories
    property string source: ""
    property string extension: ""
    property var pairs: []
    readonly property int cancelIndex: -2
    property int selected: -1
    readonly property bool cancelHovered: selected === cancelIndex
    property bool choosing: false
    readonly property bool showing: source.length > 0
    readonly property real step: 2 * Math.PI / Math.max(1, pairs.length)
    readonly property string target: selected < 0 ? "" : pairs[selected].split(':')[1]
    readonly property string filename: showing ? Neat.displayPath(source).split('/').pop() : ""

    function prepare(url) {
        // Reset even when the next drag has the same URL and conversion pairs.
        pairs = [];
        selected = -1;
        source = url.toString();
        const dot = filename.lastIndexOf('.');
        extension = dot > 0 ? filename.slice(dot + 1).toUpperCase() : '';
        const input = extension === 'JPEG' ? 'JPG' : extension;
        pairs = categories.reduce((all, c) => all.concat(c.pairs), []).filter(pair => pair.split(':')[0].toUpperCase() === input);
        hubEntrance.restart();
    }
    function dismiss() {
        selected = -1;
        choosing = false;
        hubEntrance.stop();
        source = '';
    }
    function choose() {
        if (selected < 0 || Swap.busy)
            return;
        Swap.convert(source, pairs[selected]);
        dismiss();
    }
    function sector(x, y) {
        const dx = x - ring.x - ring.width / 2;
        const dy = y - ring.y - ring.height / 2;
        const radius = Math.hypot(dx, dy);
        if (pairs.length && radius <= hub.radius)
            return cancelIndex;
        if (!pairs.length || radius < ring.inner || radius > ring.outer + ring.push)
            return -1;
        // The first label is at twelve o'clock; sectors proceed clockwise.
        const angle = Math.atan2(dx, -dy);
        const nearest = Math.round(angle / step);
        const edgeDistance = radius * Math.sin(step / 2 - Math.abs(angle - nearest * step));
        if (pairs.length > 1 && edgeDistance < ring.gap / 2)
            return -1;
        const index = (nearest + pairs.length) % pairs.length;
        return radius <= ring.outer || index === selected ? index : -1;
    }
    onEntered: event => {
        event.accepted = !choosing && !Swap.busy && event.hasUrls && event.urls.length === 1 && event.urls[0].toString().startsWith('file:') && !!(event.supportedActions & Qt.CopyAction);
        if (event.accepted) {
            event.accept(Qt.CopyAction);
            prepare(event.urls[0]);
            selected = sector(event.x, event.y);
        }
    }
    onPositionChanged: event => {
        event.accept(Qt.CopyAction);
        selected = sector(event.x, event.y);
    }
    onExited: if (!choosing)
        dismiss()
    onDropped: event => {
        selected = sector(event.x, event.y);
        if (cancelHovered || !pairs.length || Swap.busy) {
            event.accepted = false;
            dismiss();
            return;
        }
        event.accept(Qt.CopyAction);
        if (selected >= 0) {
            choose();
        } else {
            choosing = true;
            overlay.forceActiveFocus();
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Theme.scrim, 0.80)
        radius: Theme.radius(20)
        opacity: chooser.showing ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 400
            }
        }
    }
    Item {
        id: overlay
        anchors.fill: parent
        visible: chooser.showing
        Keys.onEscapePressed: chooser.dismiss()
        Keys.onRightPressed: if (chooser.choosing)
            chooser.selected = (Math.max(-1, chooser.selected) + 1) % chooser.pairs.length
        Keys.onLeftPressed: if (chooser.choosing)
            chooser.selected = (Math.max(0, chooser.selected) + chooser.pairs.length - 1) % chooser.pairs.length
        Keys.onReturnPressed: chooser.choose()
        Keys.onEnterPressed: chooser.choose()
        MouseArea {
            anchors.fill: parent
            enabled: chooser.choosing
            hoverEnabled: true
            cursorShape: chooser.selected === -1 ? Qt.ArrowCursor : Qt.PointingHandCursor
            onPositionChanged: mouse => chooser.selected = chooser.sector(mouse.x, mouse.y)
            onExited: chooser.selected = -1
            onClicked: mouse => {
                chooser.selected = chooser.sector(mouse.x, mouse.y);
                if (chooser.selected >= 0)
                    chooser.choose();
                else if (chooser.cancelHovered || Math.hypot(mouse.x - width / 2, mouse.y - height / 2) > ring.outer)
                    chooser.dismiss();
            }
        }
        Item {
            id: ring
            anchors.centerIn: parent
            width: Math.max(0, Math.min(352, parent.width - 32, parent.height - 112))
            height: width
            visible: chooser.pairs.length > 0
            readonly property real outer: width / 2 - 8
            readonly property real inner: outer * 0.46
            readonly property real gap: 8
            readonly property real push: 12
            Repeater {
                model: chooser.pairs
                Global.RadialSlice {
                    id: slice
                    required property string modelData
                    count: chooser.pairs.length
                    outer: ring.outer
                    inner: ring.inner
                    gap: ring.gap
                    push: ring.push
                    highlighted: index === chooser.selected
                    Label {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: Math.sin(slice.angle) * slice.distance
                        anchors.verticalCenterOffset: -Math.cos(slice.angle) * slice.distance
                        text: slice.modelData.split(':')[1]
                        color: slice.highlighted ? Theme.primaryText : Theme.surfaceText
                        font.pixelSize: Theme.type.titleMedium
                        font.bold: true
                    }
                }
            }
        }
        Rectangle {
            id: hub
            NumberAnimation {
                id: hubEntrance
                target: hub
                property: "scale"
                from: 0
                to: 1
                duration: 350
                easing.type: Easing.InOutCubic
            }
            readonly property color accent: Qt.hsla(Theme.primaryFill.hslHue, Math.min(1, Theme.primaryFill.hslSaturation * 1.15), Theme.primaryFill.hslLightness, 1)
            anchors.centerIn: parent
            width: ring.visible ? Math.max(0, ring.inner * 2 - 24) : Math.min(320, parent.width - 24)
            height: ring.visible ? width : 100
            radius: ring.visible ? width / 2 : 20
            color: chooser.cancelHovered ? accent : Theme.surfaceContainerLow
            border.color: chooser.cancelHovered ? accent : Theme.outlineVariant
            Behavior on color {
                ColorAnimation {
                    duration: 400
                }
            }
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 4
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: chooser.cancelHovered ? qsTr("Cancel") : ring.visible ? chooser.extension : qsTr("Unsupported file type")
                    font.pixelSize: Theme.type.titleMedium
                    font.bold: true
                    color: chooser.cancelHovered ? Theme.primaryText : Theme.surfaceText
                    Behavior on color {
                        ColorAnimation {
                            duration: 400
                        }
                    }
                }
                Label {
                    visible: !chooser.cancelHovered
                    Layout.alignment: Qt.AlignHCenter
                    text: !ring.visible ? qsTr("Try another file.") : chooser.target ? '→ ' + chooser.target : qsTr("Convert to")
                    color: Theme.primary
                    font.pixelSize: Theme.type.labelLarge
                }
            }
        }
        Hint {
            anchors.bottom: ring.top
            anchors.bottomMargin: 8
            elide: Text.ElideMiddle
            text: chooser.filename
            font.pixelSize: Theme.type.labelLarge
        }
        Hint {
            visible: ring.visible
            anchors.top: ring.bottom
            anchors.topMargin: 8
            text: chooser.choosing ? qsTr("Choose a format. Click the center or press Esc to cancel.") : qsTr("Drop on a format to convert or in the center to cancel.")
        }
    }
    component Hint: Label {
        scale: hub.scale
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(implicitWidth, parent.width - 24)
        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        leftPadding: 16
        rightPadding: 16
        padding: 8
        color: Theme.surfaceText
        font.pixelSize: Theme.type.labelMedium
        background: Rectangle {
            color: Theme.surfaceContainerLow
            radius: Theme.pill(height)
        }
    }
}
