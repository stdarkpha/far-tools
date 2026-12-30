pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

ColumnLayout {
    id: results
    required property var folders
    signal addFolder
    signal removeFolder(int index)
    signal clearFolders
    property var restored: null
    spacing: height < 560 ? 8 : 12

    function capture() {
        return {
            query: controls.query,
            sort: scanned.sortIndex,
            category: scanned.categoryIndex,
            selected: scanned.selected,
            excluded: scanned.excluded,
            mode: mode.currentIndex,
            limit: table.limitIndex,
            page: table.page
        };
    }
    Component.onCompleted: {
        if (!restored)
            return;
        controls.query = restored.query;
        scanned.sortIndex = restored.sort;
        scanned.excluded = restored.excluded;
        scanned.selected = restored.selected;
        scanned.categoryIndex = scanned.categories[restored.category]?.entries.length ? restored.category : -1;
        mode.currentIndex = restored.mode;
        table.limitIndex = restored.limit;
        table.page = Math.min(restored.page, table.pages - 1);
    }

    ScannedFiles {
        id: scanned
        query: controls.query
    }

    GridLayout {
        Layout.fillWidth: true
        columns: results.width < 760 ? 1 : 2
        columnSpacing: 20
        rowSpacing: 8
        Global.ResultControls {
            id: controls
            Layout.fillWidth: true
            Layout.maximumWidth: results.width < 760 ? results.width : 420
            sortIndex: scanned.sortIndex
            onSorted: index => scanned.sortIndex = index
            options: [qsTr("Name (A–Z)"), qsTr("Name (Z–A)"), qsTr("Format (A–Z)"), qsTr("Format (Z–A)"), qsTr("Size (largest)"), qsTr("Size (smallest)"), qsTr("Date (newest)"), qsTr("Date (oldest)")]
        }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            Layout.fillWidth: true
            spacing: 12
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                text: qsTr("Organize by")
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.type.labelMedium
            }
            TabBar {
                id: mode
                Layout.preferredHeight: 32
                Layout.preferredWidth: 208
                Material.background: "transparent"
                Material.elevation: 0
                Global.ModeTab {
                    text: qsTr("Categories")
                }
                Global.ModeTab {
                    text: qsTr("Extensions")
                }
            }
            Global.Button {
                id: process
                enabled: scanned.selected.length > 0
                Layout.preferredHeight: 32
                verticalPadding: 0
                spacing: 4
                font.pixelSize: Theme.type.labelMedium
                background.layer.enabled: false
                topInset: 0
                bottomInset: 0
                leftPadding: 12
                rightPadding: 32
                text: scanned.selected.length ? qsTr("Process (%1)").arg(scanned.selected.length) : qsTr("Process")
                icon.source: "../../assets/icons/sparkles.svg"
                icon.color: process.enabled ? Theme.primaryText : Theme.disabledText
                icon.width: 16
                icon.height: 16
                Material.background: enabled ? Theme.primaryFill : Theme.disabledContainer
                Material.foreground: enabled ? Theme.primaryText : Theme.disabledText
                Material.elevation: 0
                Impl.ColorImage {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    source: "../../assets/icons/chevron-down.svg"
                    sourceSize: Qt.size(16, 16)
                    color: process.enabled ? Theme.primaryText : Theme.disabledText
                }
                onClicked: actions.popup(process, process.width - actions.width, process.height + 4)
                Global.Menu {
                    id: actions
                    Global.MenuItem {
                        text: qsTr("By category presets")
                        icon.source: "../../assets/icons/folder.svg"
                        onTriggered: processDialog.choose("category", text)
                    }
                    Global.MenuItem {
                        text: qsTr("By file extensions")
                        icon.source: "../../assets/icons/file.svg"
                        onTriggered: processDialog.choose("extension", text)
                    }
                    MenuSeparator {}
                    Global.MenuItem {
                        text: qsTr("Direct selection (%1)").arg(scanned.selected.length)
                        enabled: scanned.selected.length > 0
                        icon.source: "../../assets/icons/check.svg"
                        onTriggered: processDialog.choose("selection", text)
                    }
                }
            }
        }
    }

    Presets {
        Layout.fillWidth: true
        visible: mode.currentIndex === 0 && Neat.presets.count > 0
        preview: scanned
    }

    Extensions {
        Layout.fillWidth: true
        Layout.maximumHeight: results.height < 560 ? 96 : 176
        visible: mode.currentIndex === 1
        preview: scanned
    }

    FolderBreakdown {
        Layout.fillWidth: true
        expanded: results.height >= 560
        folders: results.folders
        preview: scanned
        onAddFolder: results.addFolder()
        onRemoveFolder: index => results.removeFolder(index)
        onClearFolders: results.clearFolders()
    }
    FileTable {
        id: table
        Layout.fillWidth: true
        Layout.fillHeight: true
        preview: scanned
    }
    ProcessDialog {
        id: processDialog
        files: scanned
    }
}
