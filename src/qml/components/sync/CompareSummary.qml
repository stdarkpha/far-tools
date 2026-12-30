pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

Global.CardPane {
    id: summary
    required property var binding
    required property var result
    required property bool busy
    property bool expanded: true
    property Global.LayoutMemory memory: Global.LayoutMemory {
        key: "compare"
    }
    // Replaces the caller's size-based default once the user has chosen.
    Component.onCompleted: if (memory.store.value !== undefined)
        expanded = memory.flag(true)
    signal back
    signal rescan
    signal editFolders
    signal failed(string message)
    readonly property var counts: result ? [result.files - result.differences, result.missing, result.conflicts] : []
    readonly property var colors: [Theme.primary, Theme.tertiary, Theme.error]
    Material.background: Theme.panel
    Material.roundedScale: Material.LargeScale
    Material.elevation: 0
    horizontalPadding: 16
    verticalPadding: 12
    contentItem: ColumnLayout {
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Label {
                text: qsTr("Resolve Conflict")
                Layout.preferredHeight: 28
                leftPadding: 12
                rightPadding: 12
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: Theme.type.labelMedium
                font.weight: Font.Medium
                color: Theme.primaryText
                background: Rectangle {
                    radius: Theme.pill(height)
                    color: Theme.primaryFill
                }
            }
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 8
                text: qsTr("Folder Comparison")
                elide: Text.ElideRight
                color: Theme.cardTitle
                font.pixelSize: Theme.type.labelLarge
                font.weight: Font.Medium
            }
            Global.FolderActions {
                compact: summary.width < 760
                expanded: summary.expanded
                busy: summary.busy
                bindingMode: true
                onRescan: summary.rescan()
                onUpdateBinding: summary.editFolders()
                onExit: summary.back()
                onToggle: summary.memory.store.value = summary.expanded = !summary.expanded
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: details.implicitHeight * reveal
            property real reveal: summary.expanded ? 1 : 0
            Behavior on reveal {
                NumberAnimation {
                    duration: 400
                    easing.type: Easing.InOutCubic
                }
            }
            clip: true
            visible: reveal > 0
            opacity: reveal
            ColumnLayout {
                id: details
                width: parent.width
                spacing: 8
                ListView {
                    id: locations
                    Layout.topMargin: 8
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    orientation: ListView.Horizontal
                    spacing: 8
                    clip: true
                    model: summary.binding.paths
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.horizontal: Global.ScrollThumb {}
                    delegate: Global.DirectoryButton {
                        numbered: true
                        onOpenFailed: message => summary.failed(message)
                    }
                }
                RowLayout {
                    visible: !!summary.result
                    Layout.fillWidth: true
                    spacing: 16
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("%1 files").arg(summary.result?.files ?? 0)
                        font.pixelSize: Theme.type.titleLarge
                        elide: Text.ElideRight
                    }
                    Repeater {
                        model: summary.counts
                        Label {
                            required property int index
                            required property int modelData
                            text: [qsTr("Identical"), qsTr("Missing"), qsTr("Conflicts")][index] + "  " + modelData
                            font.pixelSize: Theme.type.labelMedium
                            color: summary.colors[index]
                        }
                    }
                }
                Row {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 8
                    visible: !!summary.result?.files
                    Repeater {
                        model: summary.counts
                        Rectangle {
                            required property int index
                            required property int modelData
                            width: Math.max(0, parent.width * modelData / Math.max(1, summary.result?.files ?? 0) - 2)
                            height: 8
                            radius: 4
                            color: summary.colors[index]
                            Behavior on width {
                                NumberAnimation {
                                    duration: 400
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
