pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as ControlsImpl
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

// Path bar across the top; quick access and the drop area share the row below.
ColumnLayout {
    id: explorer
    required property var navigation
    property string prompt: qsTr("Drop folders here")
    property string description: qsTr("Drop one or more folders, or browse this location.")
    signal choose(var urls)
    signal browse()
    Layout.fillWidth: true
    Layout.fillHeight: true
    spacing: 8
    FolderBreadcrumb {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.bottomMargin: 2
        location: explorer.navigation.location
        canGoBack: explorer.navigation.canGoBack
        canGoForward: explorer.navigation.canGoForward
        onBack: explorer.navigation.back()
        onForward: explorer.navigation.forward()
        onReset: explorer.navigation.navigate(explorer.navigation.home)
        onSelectFolder: folder => explorer.choose([folder])
        onNavigate: destination => explorer.navigation.navigate(destination)
    }
    SplitView {
        id: panes
        property Global.LayoutMemory memory: Global.LayoutMemory {
            key: "picker"
            view: panes
        }
        Layout.fillWidth: true
        Layout.fillHeight: true
        handle: PaneDivider {}
        DirectorySidebar {
            SplitView.minimumWidth: 144
            SplitView.preferredWidth: 188
            SplitView.maximumWidth: Math.min(360, explorer.width - 352)
            visible: explorer.width >= 496
            location: explorer.navigation.location
            onNavigate: destination => explorer.navigation.navigate(destination)
        }
        Global.CardPane {
            id: workspace
            SplitView.fillWidth: true
            SplitView.minimumWidth: 340
            padding: 16
            readonly property bool dragging: drop.containsDrag
            Material.background: dragging ? Theme.primaryContainer : Theme.panel
            Material.roundedScale: Material.LargeScale
            Material.elevation: 0

            DropArea {
                id: drop
                anchors.fill: parent
                anchors.margins: -16
                onEntered: drag => drag.accepted = drag.hasUrls && !!(drag.supportedActions & Qt.CopyAction)
                onDropped: event => {
                    explorer.choose(event.urls);
                    event.accept(Qt.CopyAction);
                }
            }
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width
                spacing: 8
                Global.Button {
                    id: folderIcon
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredHeight: 56
                    Layout.preferredWidth: 56
                    visible: workspace.dragging || workspace.height >= 256
                    topInset: 0
                    bottomInset: 0
                    leftPadding: 0
                    rightPadding: 0
                    verticalPadding: 0
                    text: qsTr("Browse folders")
                    flat: true
                    Material.elevation: 0
                    contentItem: Global.FolderIcon {
                        externalHover: chooseButton.hovered
                        color: Theme.primaryFill
                        icon: Qt.resolvedUrl(workspace.dragging ? "../../assets/icons/plus.svg" : "../../assets/icons/folder-search.svg")
                    }
                    SequentialAnimation on scale {
                        running: workspace.dragging
                        loops: Animation.Infinite
                        NumberAnimation {
                            from: 1
                            to: 1.14
                            duration: 480
                            easing.type: Easing.InOutSine
                        }
                        NumberAnimation {
                            from: 1.14
                            to: 1
                            duration: 1200
                            easing.type: Easing.InOutSine
                        }
                        onStopped: folderIcon.scale = 1
                    }
                    onClicked: explorer.browse()
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 16
                    text: workspace.dragging ? qsTr("Release to add folders") : explorer.prompt

                    font.pixelSize: Theme.type.titleMedium
                    color: workspace.dragging ? Theme.primaryContainerText : Theme.surfaceText
                }
                Label {
                    Layout.fillWidth: true
                    visible: !workspace.dragging
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: explorer.description
                    font.pixelSize: Theme.type.bodySmall
                    color: Theme.surfaceVariantText
                }
                Global.Button {
                    id: chooseButton
                    hoverEnabled: true
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 8
                    visible: !workspace.dragging
                    text: qsTr("Choose folder")
                    icon.source: "../../assets/icons/folder-plus.svg"
                    Material.background: Theme.primaryFill
                    icon.color: Theme.primaryText
                    // Material's default highlighted label can ignore the palette's on-primary color.
                    contentItem: ControlsImpl.IconLabel {
                        text: chooseButton.text
                        font: chooseButton.font
                        spacing: chooseButton.spacing
                        icon: chooseButton.icon
                        color: Theme.primaryText
                    }
                    Material.elevation: 0
                    scale: 1
                    onPressed: bounceChoose.stop()
                    onClicked: {
                        bounceChoose.restart()
                        explorer.browse()
                    }
                    SequentialAnimation {
                        id: bounceChoose
                        NumberAnimation { target: chooseButton; property: "scale"; from: 0.92; to: 1.06; duration: 120; easing.type: Easing.OutQuad }
                        NumberAnimation { target: chooseButton; property: "scale"; to: 1.0; duration: 280; easing.type: Easing.OutElastic; easing.amplitude: 0.8; easing.period: 0.45 }
                    }
                }
            }
        }
    }
}
