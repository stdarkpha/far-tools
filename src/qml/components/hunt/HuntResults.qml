pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

HuntReview {
    id: results
    readonly property var filtered: filterGroups(controls.query, controls.sortIndex, category.currentIndex)
    onFilteredChanged: table.page = 0
    view: () => ({
                query: controls.query,
                sort: controls.sortIndex,
                category: category.currentIndex,
                limit: table.limitIndex,
                page: table.page
            })
    Component.onCompleted: {
        if (!saved)
            return;
        controls.query = saved.query;
        controls.sortIndex = saved.sort;
        category.currentIndex = saved.category;
        table.limitIndex = saved.limit;
        table.page = Math.min(saved.page, table.pages - 1);
    }
    component Tool: Global.ActionToolButton {
        Layout.preferredWidth: 48
        Layout.preferredHeight: 48
        icon.width: 16
        icon.height: 16
        Global.HoverTip {}
    }
    component Caption: Label {
        font.pixelSize: Theme.type.labelMedium
        color: Theme.surfaceVariantText
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    Global.FolderPanel {
        Layout.fillWidth: true
        expanded: results.height >= 560
        folders: results.report.folders
        modeText: qsTr("Exact duplicates")
        modeHint: qsTr("Scan options")
        onConfigure: results.configure()
        onRescan: results.rescan()
        onAddFolder: results.add()
        onClearFolders: results.clear()
        onRemoveFolder: index => results.remove(index)
        onOpenFailed: message => results.openFailed(message)
        statistics: HuntStats { review: results }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: results.width < 760 ? 1 : 2
        columnSpacing: 8
        rowSpacing: 8
        Global.ResultControls {
            id: controls
            Layout.fillWidth: true
            Layout.maximumWidth: 420
            options: [qsTr("Extra size"), qsTr("Most copies"), qsTr("Name (A–Z)")]
            onSorted: index => sortIndex = index
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Item {
                Layout.fillWidth: true
            }
            Global.ComboBox {
                id: category
                compact: true
                Layout.preferredWidth: 148
                model: results.categories
            }
            Tool {
                Layout.preferredWidth: 28
                text: results.expandAll ? qsTr("Collapse all") : qsTr("Expand all")
                icon.source: "../../assets/icons/chevron-down.svg"
                rotation: results.expandAll ? 180 : 0
                onClicked: {
                    results.expanded = new Set();
                    results.expandAll = !results.expandAll;
                }
            }
            Tool {
                Layout.preferredWidth: 32
                text: qsTr("Select extra copies in filtered groups")
                icon.source: "../../assets/icons/square-check.svg"
                enabled: results.filtered.length > 0
                onClicked: bulk.popup()
                Global.Menu {
                    id: bulk
                    Repeater {
                        model: results.keepOptions
                        Global.MenuItem {
                            required property int index
                            required property string modelData
                            text: modelData
                            onTriggered: results.keep(results.filtered, index)
                        }
                    }
                }
            }
            Caption {
                visible: results.selected.size > 0
                text: qsTr("%1 selected").arg(results.selected.size)
                color: Theme.primary
            }
            Tool {
                visible: results.selected.size > 0
                text: qsTr("Quarantine")
                icon.source: "../../assets/icons/archive.svg"
                onClicked: results.process('quarantine', Array.from(results.selected))
            }
            Tool {
                visible: results.selected.size > 0
                text: qsTr("Delete permanently")
                icon.source: "../../assets/icons/trash.svg"
                icon.color: enabled ? Theme.error : Theme.disabledText
                onClicked: results.process('delete', Array.from(results.selected))
            }
            Tool {
                visible: results.selected.size > 0
                text: qsTr("Clear selection")
                icon.source: "../../assets/icons/x.svg"
                onClicked: results.selected = new Set()
            }
        }
    }
    Global.ResultTable {
        id: table
        Layout.fillHeight: true
        Layout.fillWidth: true
        Layout.minimumHeight: 0
        rows: results.filtered
        pageSizes: [25, 50, 100, 200]
        totalText: qsTr("%1 groups").arg(results.filtered.length)
        emptyText: results.report.groups.length ? qsTr("No matching groups") : qsTr("No duplicate files found")
        rowDelegate: Column {
            id: group
            required property var modelData
            readonly property var files: modelData.files
            readonly property string key: files[0].url
            readonly property bool opened: results.expandAll !== results.expanded.has(key)
            readonly property int count: files.filter(f => results.selected.has(f.url)).length
            width: ListView.view.width
            RowLayout {
                width: parent.width
                height: 48
                spacing: 4
                Tool {
                    text: group.opened ? qsTr("Collapse group") : qsTr("Expand group")
                    icon.source: "../../assets/icons/chevron-down.svg"
                    icon.color: group.opened ? Theme.primary : Theme.surfaceVariantText
                    rotation: group.opened ? 180 : 0
                    Behavior on rotation {
                        NumberAnimation {
                            duration: 400
                            easing.type: Easing.OutCubic
                        }
                    }
                    onClicked: results.toggleGroup(group.key)
                }
                Global.Button {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: 32
                    flat: true
                    topInset: 0
                    bottomInset: 0
                    horizontalPadding: 8
                    verticalPadding: 0
                    onClicked: results.toggleGroup(group.key)
                    contentItem: Caption {
                        text: group.files[0].name
                        color: group.opened ? Theme.primary : Theme.surfaceText
                        font.pixelSize: Theme.type.labelLarge
                        font.weight: Font.DemiBold
                        verticalAlignment: Text.AlignVCenter
                    }
                }
                Caption {
                    text: qsTr("%1 copies").arg(group.files.length)
                    color: Theme.primary
                    leftPadding: 8
                    rightPadding: 8
                    topPadding: 4
                    bottomPadding: 4
                    background: Rectangle {
                        radius: Theme.pill(height)
                        color: Qt.alpha(Theme.primary, 0.12)
                    }
                }
                Caption {
                    Layout.preferredWidth: 88
                    horizontalAlignment: Text.AlignRight
                    color: Theme.tertiary
                    font.weight: Font.Medium
                    text: Qt.locale().formattedDataSize(group.modelData.bytes)
                }
                Caption {
                    visible: group.count > 0
                    text: qsTr("%1 selected").arg(group.count)
                    color: Theme.primary
                }
                Tool {
                    text: qsTr("Choose which copy to keep")
                    icon.source: "../../assets/icons/ellipsis-horizontal.svg"
                    onClicked: menu.popup()
                    Global.Menu {
                        id: menu
                        Repeater {
                            model: results.keepOptions
                            Global.MenuItem {
                                required property int index
                                required property string modelData
                                text: modelData
                                onTriggered: {
                                    results.keep([group.modelData], index);
                                    if (!group.opened)
                                        results.toggleGroup(group.key);
                                }
                            }
                        }
                    }
                }
            }
            Item {
                id: body
                width: parent.width
                height: content.implicitHeight * reveal
                opacity: reveal
                clip: true
                property real reveal: group.opened ? 1 : 0
                Behavior on reveal {
                    NumberAnimation {
                        duration: 400
                        easing.type: Easing.InOutCubic
                    }
                }
                Loader {
                    id: content
                    width: parent.width
                    active: group.opened || body.reveal > 0
                    sourceComponent: filesView
                    Component {
                        id: filesView
                        HuntFiles {
                            groupData: group.modelData
                            selection: results.selected
                            lastCopy: group.count === group.files.length - 1
                            onToggle: file => results.toggle(file)
                        }
                    }
                }
            }
        }
    }
}
