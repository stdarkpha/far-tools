pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

// Mini app window on an accent backdrop, with the mode name below.
AbstractButton {
    id: card
    required property string scheme // light | dark | auto
    checkable: true
    autoExclusive: true
    hoverEnabled: true
    padding: 0
    Accessible.role: Accessible.RadioButton
    Accessible.name: text
    Global.PressFeedback {
        control: card
        pressedScale: 0.97
    }

    // App shell: sidebar | main (top bar, page content). One flat tone per side.
    // Outer corners match the thumbnail, so no rounded clipping is needed.
    component Skeleton: Rectangle {
        id: shell
        required property var tones
        readonly property color ink: Qt.alpha(tones.on_surface_variant, 0.45)
        color: tones.surface
        topLeftRadius: Theme.radius(8)
        bottomRightRadius: Theme.radius(12)

        Rectangle {
            id: sidebar
            width: Math.round(shell.width * 0.28)
            height: shell.height
            topLeftRadius: shell.topLeftRadius
            color: shell.tones.surface_container_high

            Rectangle {
                x: 6
                y: 6
                width: 8
                height: 8
                radius: 4
                color: shell.ink
            }
            Column {
                x: 4
                y: 23
                spacing: 9
                Repeater {
                    model: 5
                    Rectangle {
                        required property int index
                        x: 2
                        width: (sidebar.width - 12) * [0.8, 1, 0.7, 0.9, 0.6][index]
                        height: 2
                        radius: 1
                        color: shell.ink
                    }
                }
            }
        }

        Item {
            anchors.fill: parent
            anchors.leftMargin: sidebar.width + 6
            anchors.rightMargin: 6
            anchors.topMargin: 6
            anchors.bottomMargin: 6

            // Top bar: title and description.
            Rectangle {
                width: parent.width * 0.36
                height: 4
                radius: 2
                color: shell.tones.surface_container_high
            }
            Rectangle {
                y: 7
                width: parent.width * 0.56
                height: 2
                radius: 1
                color: shell.tones.surface_container_high
            }

            // Page content: one wide card above two smaller ones.
            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 14
                spacing: 4
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 18
                    radius: 4
                    color: shell.tones.surface_container_high
                }
                RowLayout {
                    spacing: 4
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.horizontalStretchFactor: 2
                        radius: 4
                        color: shell.tones.surface_container_high
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.horizontalStretchFactor: 1
                        radius: 4
                        color: shell.tones.surface_container_high
                    }
                }
            }
        }
    }

    contentItem: ColumnLayout {
        spacing: 4
        // Selection ring, separated from the thumbnail by a gap.
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 104
            radius: Theme.radius(16)
            color: "transparent"
            border.width: 2
            border.color: Qt.alpha(Theme.primary, card.checked ? 1 : card.visualFocus ? 0.7 : card.hovered ? 0.3 : 0)
            Behavior on border.color {
                ColorAnimation {
                    duration: 400
                    easing.type: Easing.OutCubic
                }
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: Theme.radius(12)
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: Theme.primary
                    }
                    GradientStop {
                        position: 1
                        color: Qt.lighter(Theme.primary, 1.4)
                    }
                }
                Item {
                    id: frame
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.topMargin: 12
                    readonly property real split: card.scheme === "auto" ? Math.round(width / 2) : card.scheme === "light" ? width : 0

                    // The same skeleton twice, each clipped to its side of the split.
                    Item {
                        visible: width > 0
                        width: frame.split
                        height: frame.height
                        clip: true
                        Skeleton {
                            width: frame.width
                            height: frame.height
                            tones: Theme.lightTokens
                        }
                    }
                    Item {
                        visible: width > 0
                        x: frame.split
                        width: frame.width - frame.split
                        height: frame.height
                        clip: true
                        Skeleton {
                            x: -frame.split
                            width: frame.width
                            height: frame.height
                            tones: Theme.darkTokens
                        }
                    }
                }
            }
        }
        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: card.text
            elide: Text.ElideRight
            font.pixelSize: Theme.type.labelMedium
            font.weight: card.checked ? Font.DemiBold : Font.Normal
            color: card.checked ? Theme.surfaceText : Theme.surfaceVariantText
            Behavior on color {
                ColorAnimation {
                    duration: 400
                }
            }
        }
    }
}
