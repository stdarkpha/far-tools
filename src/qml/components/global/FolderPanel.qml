pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "." as Global

CardPane {
    id: breakdown
    required property var folders
    required property string modeText
    required property string modeHint
    required property Component statistics
    signal configure()
    signal rescan()
    signal openFailed(string message)
    signal addFolder()
    signal removeFolder(int index)
    signal clearFolders()
    property string heading: qsTr("Folder breakdown")
    property bool editablePaths: false
    signal replaceFolder(int index)
    property bool expanded: true
    property LayoutMemory memory: LayoutMemory {
        key: Navigation.current + "-folders"
    }
    // Replaces the caller's size-based default once the user has chosen.
    Component.onCompleted: if (memory.store.value !== undefined)
        expanded = memory.flag(true)
    readonly property real buttonPressScale: 0.92
    property real reveal: expanded ? 1 : 0
    // Open the viewport early so the full body is visible while it fades in.
    readonly property real heightProgress: 1 - Math.pow(1 - reveal, 3)
    Behavior on reveal {
        NumberAnimation { duration: 400; easing.type: Easing.Linear }
    }
    horizontalPadding: 16
    verticalPadding: 12
    Material.background: Theme.panel
    Material.roundedScale: Material.LargeScale
    Material.elevation: 0

    ColumnLayout {
        width: breakdown.availableWidth
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Global.Button {
                id: scanToggle
                PressFeedback { control: scanToggle; pressedScale: breakdown.buttonPressScale }
                Layout.preferredHeight: 28
                verticalPadding: 0
                background.layer.enabled: false
                topInset: 0; bottomInset: 0
                leftPadding: 12; rightPadding: 12
                text: breakdown.modeText
                font.pixelSize: Theme.type.labelMedium
                Material.background: Theme.primaryFill
                Material.foreground: Theme.primaryText
                Material.elevation: 0
                HoverTip { text: breakdown.modeHint }
                onClicked: breakdown.configure()
            }
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 8
                text: breakdown.heading
                color: Theme.cardTitle
                font.pixelSize: Theme.type.labelLarge
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
            FolderActions {
                compact: breakdown.width < 760
                expanded: breakdown.expanded
                onRescan: breakdown.rescan()
                onAddFolder: breakdown.addFolder()
                onClearFolders: breakdown.clearFolders()
                onToggle: breakdown.memory.store.value = breakdown.expanded = !breakdown.expanded
            }
        }
        // Only the viewport collapses; the contents retain their natural height.
        Item {
            Layout.fillWidth: true
            implicitHeight: (body.implicitHeight + body.spacing) * breakdown.heightProgress
            clip: true
            enabled: breakdown.expanded
            visible: breakdown.reveal > 0
            ColumnLayout {
                id: body
                opacity: breakdown.reveal
                layer.enabled: opacity > 0 && opacity < 1
                width: parent.width
                y: spacing
                spacing: 8
                ListView {
                    id: paths
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    orientation: ListView.Horizontal
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: 8
                    model: breakdown.folders
                    ScrollBar.horizontal: ScrollThumb {}
                    delegate: DirectoryButton {
                        removable: !breakdown.editablePaths || paths.count > 1
                        replaceable: breakdown.editablePaths
                        onReplaceRequested: breakdown.replaceFolder(index)
                        onRemoveRequested: breakdown.removeFolder(index)
                        onOpenFailed: message => breakdown.openFailed(message)
                    }
                }
                Loader {
                    Layout.fillWidth: true
                    sourceComponent: breakdown.statistics
                }
            }
        }
    }
}
