pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

Global.ResultTable {
    id: table
    required property string selection
    required property string pointed
    required property real total
    signal hover(string url)
    signal toggle(string url)

    minimumContentWidth: 480
    readonly property int barWidth: width >= 640 ? 160 : 104
    pagerVisible: rows.length > pageSizes[0]
    totalText: qsTr("%1 items").arg(rows.length)

    component Caption: Label {
        font.pixelSize: Theme.type.labelMedium
        color: Theme.surfaceVariantText
        elide: Text.ElideRight
    }

    heading: Item {
        implicitHeight: 32
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 16
            spacing: 8
            Caption {
                Layout.preferredWidth: 32
                text: "#"
            }
            Caption {
                Layout.fillWidth: true
                text: qsTr("Name")
            }
            Caption {
                Layout.preferredWidth: 48
                text: qsTr("Type")
            }
            Caption {
                Layout.preferredWidth: table.barWidth + 56
                text: qsTr("Share")
            }
            Caption {
                Layout.preferredWidth: 72
                horizontalAlignment: Text.AlignRight
                text: qsTr("Size")
            }
        }
    }

    rowDelegate: ItemDelegate {
        id: row
        required property var modelData
        required property int index
        readonly property color swatch: Theme.chartColors[modelData.rank % Theme.chartColors.length]
        readonly property real share: modelData.size / Math.max(1, table.total)
        width: ListView.view.width
        height: 40
        verticalPadding: 0
        leftPadding: 8
        rightPadding: 16
        hoverEnabled: true
        highlighted: table.selection === modelData.url || table.pointed === modelData.url
        Accessible.name: modelData.name
        background: Global.RoundedState {
            control: row
            color: table.selection === row.modelData.url ? Theme.secondaryContainer : row.highlighted ? Qt.alpha(Theme.primary, 0.12) : "transparent"
        }
        onHoveredChanged: table.hover(hovered ? modelData.url : "")
        onClicked: table.toggle(modelData.url)

        contentItem: RowLayout {
            spacing: 8
            Caption {
                Layout.preferredWidth: 32
                text: table.page * table.pageSize + row.index + 1
            }
            Rectangle {
                Layout.preferredWidth: 8
                Layout.preferredHeight: 8
                radius: 2
                color: row.swatch
            }
            Loader {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                sourceComponent: row.modelData.dir ? folderIcon : fileIcon
                Component {
                    id: folderIcon
                    Global.FolderIcon {
                        layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
                        externalHover: row.hovered
                    }
                }
                Component {
                    id: fileIcon
                    Global.FileIcon {
                        layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
                        ext: row.modelData.ext
                        icon: ext ? "" : "../../assets/icons/file.svg"
                    }
                }
            }
            Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: row.modelData.name
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                font.pixelSize: Theme.type.labelLarge
            }
            Caption {
                Layout.preferredWidth: 48
                text: row.modelData.dir ? qsTr("Folder") : qsTr("File")
                color: row.modelData.dir ? Theme.surfaceVariantText : Theme.primary
            }
            ShareBar {
                Layout.preferredWidth: table.barWidth
                Layout.preferredHeight: 20
                value: row.share
                tint: row.swatch
            }
            Caption {
                Layout.preferredWidth: 48
                horizontalAlignment: Text.AlignRight
                text: (row.share * 100).toFixed(1) + "%"
            }
            Caption {
                Layout.preferredWidth: 72
                horizontalAlignment: Text.AlignRight
                color: Theme.surfaceText
                text: Qt.locale().formattedDataSize(row.modelData.size, 1, Locale.DataSizeTraditionalFormat)
            }
        }
    }
}
