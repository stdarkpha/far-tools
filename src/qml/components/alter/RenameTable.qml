pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import QtQuick.Layouts
import fartools
import "../../composables"
import "../global" as Global

Global.ResultTable {
    id: table
    required property var selected
    required property var plan
    readonly property int selectedCount: rows.filter(f => selected.has(f.url)).length
    readonly property bool wide: width >= 680
    signal toggle(string url)
    signal selectAll(bool on)

    minimumContentWidth: 480
    pagerVisible: rows.length > pageSizes[0]
    totalText: qsTr("%1 files").arg(rows.length)

    component Caption: Label {
        font.pixelSize: Theme.type.labelMedium
        color: Theme.surfaceVariantText
        elide: Text.ElideRight
    }
    component Name: Label {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 1
        textFormat: Text.PlainText
        elide: Text.ElideMiddle
        font.pixelSize: Theme.type.labelLarge
    }

    heading: Item {
        implicitHeight: 36
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 8
            Global.SelectBox {
                Accessible.name: qsTr("Select all files")
                enabled: table.rows.length > 0
                Binding on checkState {
                    value: !table.selectedCount ? Qt.Unchecked : table.selectedCount === table.rows.length ? Qt.Checked : Qt.PartiallyChecked
                }
                nextCheckState: () => table.selectedCount === table.rows.length ? Qt.Unchecked : Qt.Checked
                onClicked: table.selectAll(table.selectedCount < table.rows.length)
            }
            Item {
                Layout.preferredWidth: 24
            }
            Caption {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: qsTr("Original name")
            }
            Item {
                Layout.preferredWidth: 16
            }
            Caption {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: qsTr("New name")
            }
            Caption {
                Layout.preferredWidth: 72
                horizontalAlignment: Text.AlignRight
                text: qsTr("Size")
            }
            Caption {
                visible: table.wide
                Layout.preferredWidth: 88
                text: qsTr("Modified")
            }
            Caption {
                Layout.preferredWidth: 80
                text: qsTr("Status")
            }
        }
    }

    rowDelegate: ItemDelegate {
        id: row
        required property var modelData
        readonly property var change: table.plan.changes[modelData.url] ?? null
        width: ListView.view.width
        height: 40
        verticalPadding: 0
        horizontalPadding: 8
        hoverEnabled: true
        highlighted: table.selected.has(modelData.url)
        Accessible.name: modelData.name
        background: Global.RoundedState {
            control: row
            color: row.highlighted ? Theme.secondaryContainer : "transparent"
        }
        onClicked: table.toggle(modelData.url)

        contentItem: RowLayout {
            spacing: 8
            Global.SelectBox {
                rowPressed: row.pressed
                Accessible.name: qsTr("Select %1").arg(row.modelData.name)
                Binding on checked {
                    value: row.highlighted
                }
                onClicked: table.toggle(row.modelData.url)
            }
            Global.FileIcon {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                // Rasterize the shape on the software renderer so ListView clips it at the footer.
                layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
                ext: row.modelData.ext
                icon: ext ? "" : "../../assets/icons/file.svg"
            }
            Name {
                text: row.modelData.name
                HoverHandler {
                    id: pathHover
                }
                Global.HoverTip {
                    visible: pathHover.hovered
                    text: Neat.displayPath(row.modelData.url)
                }
            }
            Impl.ColorImage {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                source: "../../assets/icons/arrow-right.svg"
                sourceSize: Qt.size(16, 16)
                color: row.change ? Theme.primary : Theme.disabledText
            }
            Name {
                text: row.change ? row.change.dirs.concat(row.change.name).join("/") : row.modelData.name
                color: !row.change ? Theme.surfaceVariantText : row.change.conflict ? Theme.error : Theme.primary
                font.weight: row.change ? Font.Medium : Font.Normal
            }
            Caption {
                Layout.preferredWidth: 72
                horizontalAlignment: Text.AlignRight
                text: Qt.locale().formattedDataSize(row.modelData.size)
            }
            Caption {
                visible: table.wide
                Layout.preferredWidth: 88
                text: Qt.formatDate(new Date(row.modelData.mtime), "d MMM yyyy")
            }
            Caption {
                Layout.preferredWidth: 80
                text: !row.change ? qsTr("Unchanged") : row.change.conflict ? qsTr("Conflict") : table.plan.copy ? qsTr("Will copy") : table.plan.target ? qsTr("Will move") : qsTr("Will rename")
                color: !row.change ? Theme.surfaceVariantText : row.change.conflict ? Theme.error : Theme.primary
            }
        }
    }
}
