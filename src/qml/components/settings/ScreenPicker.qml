pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import fartools
import "../../composables"

// Eyedropper: freezes every screen and magnifies the pixels around the cursor.
Instantiator {
    id: picker
    signal picked(string hex)

    function start() {
        // Grab everything before the first overlay shows up.
        model = Array.from(Qt.application.screens, s => ({
                    screen: s,
                    source: Matugen.grabScreen(s.name, s.virtualX, s.virtualY, Math.round(s.width * s.devicePixelRatio), Math.round(s.height * s.devicePixelRatio))
                })).filter(shot => shot.source);
    }
    function finish(hex: string) {
        if (hex)
            picked(hex);
        // Not from inside the handler of a window that this destroys.
        Qt.callLater(() => {
            picker.model = [];
            Matugen.dropShots();
        });
    }

    model: []
    delegate: Window {
        id: overlay
        required property var modelData
        // Pixel of the frozen image under the cursor.
        readonly property int column: Math.min(frozen.sourceSize.width - 1, Math.floor(mouse.mouseX * frozen.sourceSize.width / frozen.width))
        readonly property int row: Math.min(frozen.sourceSize.height - 1, Math.floor(mouse.mouseY * frozen.sourceSize.height / frozen.height))
        readonly property string hex: mouse.containsMouse ? Matugen.shotColor(modelData.source, column, row) : ""

        transientParent: null
        screen: modelData.screen
        x: modelData.screen.virtualX
        y: modelData.screen.virtualY
        width: modelData.screen.width
        height: modelData.screen.height
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
        visibility: Window.FullScreen
        color: Theme.surface
        title: qsTr("Pick a color")
        onClosing: picker.finish("")

        Shortcut {
            sequence: "Escape"
            onActivated: picker.finish("")
        }
        Image {
            id: frozen
            anchors.fill: parent
            source: overlay.modelData.source
            cache: false
            smooth: false
            // Never strand the user behind a blank overlay.
            onStatusChanged: if (status === Image.Error)
                picker.finish("")
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.BlankCursor
            onClicked: event => picker.finish(event.button === Qt.LeftButton ? overlay.hex : "")
        }
        Item {
            id: lens
            readonly property int cells: 15
            readonly property real cell: 10
            visible: mouse.containsMouse
            width: cells * cell
            height: width
            x: mouse.mouseX - width / 2
            y: mouse.mouseY - height / 2

            // Square on purpose: a clip works on every renderer, a round shader mask does not.
            Rectangle {
                anchors.fill: parent
                color: "#000000"
                clip: true
                Image {
                    x: (Math.floor(lens.cells / 2) - overlay.column) * lens.cell
                    y: (Math.floor(lens.cells / 2) - overlay.row) * lens.cell
                    width: sourceSize.width * lens.cell
                    height: sourceSize.height * lens.cell
                    source: overlay.modelData.source
                    cache: false
                    smooth: false
                }
            }
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                border.width: 4
                border.color: overlay.hex || "transparent"
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: -1
                color: "transparent"
                border.width: 1
                border.color: "#000000"
            }
            // The picked pixel; two tones so it reads on any color.
            Rectangle {
                anchors.centerIn: parent
                width: lens.cell + 2
                height: width
                color: "transparent"
                border.width: 1
                border.color: "#000000"
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    color: "transparent"
                    border.width: 1
                    border.color: "#ffffff"
                }
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                // Flips above the lens at the bottom edge.
                y: lens.y + lens.height + height + 8 > overlay.height ? -height - 8 : lens.height + 8
                text: overlay.hex.toUpperCase()
                color: Theme.surfaceText
                font.pixelSize: Theme.type.labelLarge
                padding: 8
                background: Rectangle {
                    radius: Theme.pill(height)
                    color: Theme.surfaceContainerHigh
                }
            }
        }
    }
}
