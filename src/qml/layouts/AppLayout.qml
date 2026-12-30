pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import fartools
import "../components/global"
import "../components/layout"
import "../composables"
import "../components/global" as Global

// Shell: navigation drawer (Pane) + Page with a top app bar (ToolBar header).
// Page content goes in as the default child.
SplitView {
    id: shell
    default property alias content: page.contentData
    property bool expanded: true
    onExpandedChanged: drawerMemory.store.value = expanded
    property Global.LayoutMemory drawerMemory: Global.LayoutMemory {
        key: "drawer"
        view: shell
    }
    Component.onCompleted: expanded = drawerMemory.flag(true)
    property real openFraction: expanded ? 1 : 0
    Behavior on openFraction {
        NumberAnimation {
            duration: 400
            easing.type: Easing.InOutCubic
        }
    }
    handle: PaneDivider {
        reveal: shell.openFraction
    }

    Pane {
        id: drawer
        visible: shell.openFraction > 0
        enabled: shell.expanded
        clip: true
        // SplitView writes preferredWidth on drag. Animate the constraint instead.
        readonly property real limit: Math.max(188, Math.min(360, shell.width - 504))
        readonly property real fullWidth: Math.max(188, Math.min(limit, SplitView.preferredWidth))
        SplitView.minimumWidth: 188 * shell.openFraction
        SplitView.preferredWidth: 224
        SplitView.maximumWidth: shell.openFraction === 1 ? limit : fullWidth * shell.openFraction
        opacity: shell.openFraction
        padding: 8
        rightPadding: 0
        Material.elevation: 0
        Material.background: "transparent"

        Item {
            width: parent.width
            height: 56
            WindowDrag {}
        }
        ColumnLayout {
            width: drawer.fullWidth - drawer.leftPadding - drawer.rightPadding
            height: drawer.availableHeight
            x: drawer.width - drawer.fullWidth
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 12
                Layout.minimumHeight: 56
                Layout.maximumHeight: 56
                FeatureLogo {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 0
                    Layout.fillHeight: true
                    feature: Navigation.currentItem.logo ? Navigation.current : "main"
                    Accessible.name: Navigation.currentItem.logo ? Navigation.currentItem.label : Qt.application.displayName
                }
                Global.ActionToolButton {
                    pressedScale: 1
                    text: qsTr("Collapse sidebar")
                    display: AbstractButton.IconOnly
                    icon.source: "../assets/icons/panel-left-close.svg"
                    HoverTip {}
                    onClicked: shell.expanded = false
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: Navigation.destinations
                ScrollBar.vertical: ScrollThumb {}

                delegate: Loader {
                    id: destination
                    required property var modelData
                    width: ListView.view.width
                    sourceComponent: modelData.section ? section : link

                    Component {
                        id: section
                        NavSection {
                            text: destination.modelData.section
                        }
                    }
                    Component {
                        id: link
                        NavItem {
                            text: destination.modelData.label
                            // Entries without a page are planned for a later milestone.
                            enabled: !!destination.modelData.page
                            opacity: enabled ? 1 : 0.4
                            spacing: 12
                            icon.source: "../assets/icons/" + destination.modelData.icon + ".svg"
                            icon.width: 20
                            icon.height: 20
                            icon.color: highlighted ? Theme.primaryContainerText : Theme.surfaceVariantText
                            highlighted: Navigation.current === destination.modelData.id
                            onClicked: Navigation.current = destination.modelData.id
                        }
                    }
                }
            }

            Label {
                text: "v" + Backend.version()
                font.pixelSize: Theme.type.labelMedium
                color: Theme.surfaceVariantText
                Layout.margins: 8
            }
        }
    }

    Page {
        id: page
        SplitView.fillWidth: true
        SplitView.minimumWidth: 492
        Material.background: "transparent"

        header: ToolBar {
            implicitHeight: 56
            Material.elevation: 0
            Material.background: "transparent"

            WindowDrag {}
            WindowButtons {
                id: windowButtons
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                anchors.rightMargin: 8
            }
            Global.ActionToolButton {
                id: expandButton
                pressedScale: 1
                opacity: 1 - shell.openFraction
                visible: opacity > 0
                enabled: !shell.expanded
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 8
                text: qsTr("Expand sidebar")
                display: AbstractButton.IconOnly
                icon.source: "../assets/icons/panel-left-open.svg"
                HoverTip {}
                onClicked: shell.expanded = true
            }
            ColumnLayout {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: (expandButton.width + 8) * expandButton.opacity
                spacing: 0
                Label {
                    text: Navigation.currentItem.label
                    color: Theme.cardTitle
                    font.pixelSize: Theme.type.titleMedium
                    font.weight: Font.Medium
                }
                Label {
                    text: Navigation.currentItem.desc
                    font.pixelSize: Theme.type.bodySmall
                    color: Theme.surfaceVariantText
                }
            }
        }
    }
}
