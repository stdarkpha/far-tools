pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../components/global" as Global
import "../components/settings"
import "../composables"

Pane {
    id: page
    property bool expanded: true
    leftPadding: expanded ? 4 : 16
    Behavior on leftPadding {
        NumberAnimation {
            duration: 400
            easing.type: Easing.InOutCubic
        }
    }
    rightPadding: 16
    topPadding: 0
    bottomPadding: 16
    Material.background: "transparent"

    // Add a tab here and its content below.
    readonly property var tabs: [
        {
            text: qsTr("General")
        },
        {
            text: qsTr("Appearance")
        },
        {
            text: qsTr("Quick Wheel")
        },
        {
            text: qsTr("About")
        }
    ]

    ColumnLayout {
        anchors.fill: parent
        spacing: 16

        Segmented {
            id: bar
            Layout.fillWidth: true
            model: page.tabs
            current: 1
            property Global.LayoutMemory memory: Global.LayoutMemory {
                key: "settings"
            }
            Component.onCompleted: current = Number(memory.store.value ?? 1)
            onCurrentChanged: {
                memory.store.value = current;
                view.contentY = 0;
                fade.restart();
            }
        }

        Flickable {
            id: view
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: content.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: Global.ScrollThumb {}

            ColumnLayout {
                id: content
                width: view.width - 12

                // Kept alive so choices survive switching tabs.
                GeneralTab {
                    Layout.fillWidth: true
                    visible: bar.current === 0
                }
                AppearanceTab {
                    Layout.fillWidth: true
                    visible: bar.current === 1
                }
                QuickWheelTab {
                    Layout.fillWidth: true
                    visible: bar.current === 2
                }
                Label {
                    Layout.fillWidth: true
                    Layout.topMargin: 48
                    visible: bar.current === 3
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("Nothing here yet")
                    color: Theme.surfaceVariantText
                }
            }
            NumberAnimation {
                id: fade
                target: content
                property: "opacity"
                from: 0
                to: 1
                duration: 400
                easing.type: Easing.OutCubic
            }
        }
    }
}
