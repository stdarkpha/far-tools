pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import fartools
import "../../composables"
import "../global" as Global

Global.ResultTable {
    id: table
    required property var roots
    required property var selected
    required property int sortIndex
    signal toggle(var items)
    signal sortName
    signal request(string action, var paths, int source, int target, bool missingOnly)
    signal failed(string message)
    pageSizes: [50, 100, 200]
    minimumContentWidth: 328 + roots.length * 176
    totalText: selected.size ? qsTr("%1 selected").arg(selected.size) : qsTr("%1 files").arg(rows.length)
    readonly property int pathWidth: 164

    component Title: Label {
        font.pixelSize: Theme.type.labelLarge
        font.weight: Font.DemiBold
        elide: Text.ElideMiddle
        textFormat: Text.PlainText
    }
    heading: Item {
        implicitHeight: 48
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 12
            Global.SelectBox {
                readonly property int count: table.entries.filter(e => table.selected.has(e.path)).length
                enabled: table.entries.length > 0
                Accessible.name: qsTr("Select this page")
                checkState: !count ? Qt.Unchecked : count === table.entries.length ? Qt.Checked : Qt.PartiallyChecked
                onClicked: table.toggle(table.entries)
            }
            Global.Button {
                id: nameSort
                Layout.fillWidth: true
                flat: true
                text: qsTr("File name") + (table.sortIndex === 0 ? " ↑" : table.sortIndex === 1 ? " ↓" : " ↑↓")
                contentItem: Title {
                    text: nameSort.text
                    verticalAlignment: Text.AlignVCenter
                }
                background: Global.RoundedState {
                    control: nameSort
                }
                onClicked: table.sortName()
            }
            Repeater {
                model: table.roots
                Title {
                    id: rootLabel
                    required property string modelData
                    required property int index
                    Layout.preferredWidth: table.pathWidth
                    leftPadding: 8
                    readonly property string path: Neat.displayPath(modelData)
                    text: "[" + (index + 1) + "] " + (path.replace(/\/$/, "").split("/").pop() || "/")
                    HoverHandler {
                        id: rootHover
                    }
                    Global.HoverTip {
                        visible: rootHover.hovered
                        text: rootLabel.path
                    }
                }
            }
            Title {
                Layout.preferredWidth: 64
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("Actions")
            }
        }
    }
    rowDelegate: ItemDelegate {
        id: row
        required property var modelData
        width: ListView.view.width
        height: 60
        horizontalPadding: 8
        verticalPadding: 0
        hoverEnabled: true
        highlighted: table.selected.has(modelData.path)
        Accessible.name: modelData.path
        background: Global.RoundedState {
            control: row
            color: row.highlighted ? Theme.secondaryContainer : "transparent"
        }
        onClicked: table.toggle([modelData])
        contentItem: RowLayout {
            spacing: 12
            Global.SelectBox {
                rowPressed: row.pressed
                checked: row.highlighted
                Accessible.name: qsTr("Select %1").arg(row.modelData.path)
                onClicked: table.toggle([row.modelData])
            }
            Label {
                Layout.fillWidth: true
                Layout.preferredWidth: 0
                leftPadding: 8
                text: row.modelData.path
                textFormat: Text.PlainText
                font.pixelSize: Theme.type.labelLarge
                elide: Text.ElideMiddle
                HoverHandler {
                    id: pathHover
                }
                Global.HoverTip {
                    visible: pathHover.hovered
                    text: row.modelData.path
                }
            }
            Repeater {
                model: table.roots.length
                Global.Button {
                    id: cell
                    required property int index
                    readonly property var file: row.modelData.records[index]
                    readonly property bool newest: row.modelData.newest === index
                    Layout.preferredWidth: table.pathWidth
                    Layout.preferredHeight: 52
                    horizontalPadding: 8
                    verticalPadding: 0
                    topInset: 0
                    bottomInset: 0
                    hoverEnabled: true
                    Accessible.name: qsTr("Location %1: %2").arg(index + 1).arg(size.text)
                    background: Global.RoundedState {
                        control: cell
                    }
                    contentItem: ColumnLayout {
                        spacing: 0
                        RowLayout {
                            spacing: 4
                            Label {
                                id: size
                                text: cell.file ? Qt.locale().formattedDataSize(cell.file.size) : qsTr("Missing")
                                font.pixelSize: Theme.type.labelMedium
                                color: cell.file ? Theme.surfaceText : Theme.surfaceVariantText
                            }
                            Label {
                                visible: cell.newest
                                text: qsTr("Newest")
                                color: Theme.primary
                                font.pixelSize: Theme.type.labelMedium
                            }
                        }
                        Label {
                            visible: !!cell.file
                            text: cell.file ? Qt.formatDateTime(new Date(cell.file.mtime), "d MMM yyyy HH:mm") : ""
                            font.pixelSize: Theme.type.bodySmall
                            color: Theme.surfaceVariantText
                        }
                    }
                    onClicked: locationMenu.popup()
                    Global.Menu {
                        id: locationMenu
                        Global.MenuItem {
                            text: cell.file ? qsTr("Use this version for all") : qsTr("Copy here")
                            icon.source: "../../assets/icons/sync-rounded.svg"
                            onTriggered: table.request("sync", [row.modelData.path], cell.file ? cell.index : -1, cell.file ? -1 : cell.index, !cell.file)
                        }
                        Global.MenuItem {
                            visible: !!cell.file
                            text: qsTr("Show in folder")
                            icon.source: "../../assets/icons/folder.svg"
                            onTriggered: FileTools.reveal(cell.file.url)
                        }
                        Global.MenuItem {
                            visible: !!cell.file
                            text: qsTr("Open file")
                            icon.source: "../../assets/icons/file.svg"
                            onTriggered: if (!Qt.openUrlExternally(cell.file.url))
                                table.failed(qsTr("Could not open this file."))
                        }
                        Global.MenuItem {
                            visible: !!cell.file
                            text: qsTr("Remove this copy")
                            destructive: true
                            icon.source: "../../assets/icons/trash.svg"
                            onTriggered: table.request("remove", [row.modelData.path], -1, cell.index, false)
                        }
                    }
                }
            }
            Item {
                Layout.preferredWidth: 64
                Layout.fillHeight: true
                Global.ActionToolButton {
                    anchors.centerIn: parent
                    width: 36
                    height: 36
                    icon.source: "../../assets/icons/ellipsis-horizontal.svg"
                    text: qsTr("File actions")
                    Global.HoverTip {}
                    onClicked: options.popup()
                    Global.Menu {
                        id: options
                        Global.MenuItem {
                            text: row.modelData.missing ? qsTr("Fill missing copies") : qsTr("Sync newest")
                            icon.source: "../../assets/icons/sync-rounded.svg"
                            onTriggered: table.request("sync", [row.modelData.path], -1, -1, row.modelData.missing)
                        }
                        Global.MenuItem {
                            text: qsTr("Remove all copies")
                            destructive: true
                            icon.source: "../../assets/icons/trash.svg"
                            onTriggered: table.request("remove", [row.modelData.path], -1, -1, false)
                        }
                    }
                }
            }
        }
    }
}
