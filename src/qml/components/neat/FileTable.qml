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
    required property ScannedFiles preview
    rows: preview.filtered
    busy: Neat.scanning
    totalText: qsTr("%1 files").arg(preview.files.length)
    readonly property int rowInset: 8
    property real formatWidth
    property real sizeWidth
    property real dateWidth

    Connections {
        target: table.preview
        function onSortIndexChanged() { table.page = 0 }
        function onCategoryIndexChanged() { table.page = 0 }
    }

    component Caption: Label {
        font.pixelSize: Theme.type.labelMedium
        color: Theme.surfaceVariantText
        elide: Text.ElideRight
    }
    component Heading: Label {
        font.pixelSize: Theme.type.labelLarge
        font.weight: Font.DemiBold
        color: Theme.surfaceText
        elide: Text.ElideRight
    }
    component SortHeading: Item {
        id: cell
        required property int column
        property alias text: heading.text
        readonly property int order: table.preview.sortIndex
        readonly property bool active: Math.floor(order / 2) === column
        // Size and date start with largest/newest, unlike the text columns.
        readonly property bool descending: (column >= 2) !== (order % 2 === 1)
        // Reserve both arrows so sorting never shifts the other columns.
        readonly property int labelWidth: Math.ceil(title.implicitWidth) + labels.spacing + heading.leftPadding + heading.rightPadding
        implicitWidth: labelWidth + Math.ceil(arrows.advanceWidth)
        Layout.minimumWidth: implicitWidth
        implicitHeight: 36
        TextMetrics { id: arrows; font: arrow.font; text: "↑↓" }
        Global.Button {
            id: heading
            width: cell.labelWidth + Math.ceil(arrow.implicitWidth)
            height: cell.height
            leftPadding: 8; rightPadding: 8
            verticalPadding: 0
            topInset: 0; bottomInset: 0
            hoverEnabled: true
            Accessible.description: !cell.active ? qsTr("Sort column") : cell.descending ? qsTr("Descending") : qsTr("Ascending")
            onClicked: table.preview.sortIndex = cell.column * 2 + (cell.active && cell.order % 2 === 0 ? 1 : 0)
            background: Global.RoundedState { control: heading }
            contentItem: RowLayout {
                id: labels
                spacing: 4
                Heading { id: title; text: heading.text; Layout.minimumWidth: Math.ceil(implicitWidth) }
                Heading {
                    id: arrow
                    text: !cell.active ? "↑↓" : cell.descending ? "↓" : "↑"
                    color: cell.active ? Theme.primary : Theme.surfaceVariantText
                }
            }
        }
    }
    component RowAction: Global.ActionToolButton {
        Layout.preferredWidth: 32
        // Material sizes the circular ripple from height; width sets the icon spacing.
        Layout.preferredHeight: 40
        icon.width: 16; icon.height: 16
        Global.HoverTip {}
    }

    heading: Item {
        implicitHeight: 48
        // Delegates live in a separate component scope from the loaded header.
        Binding {
            table.formatWidth: formatHeading.width
            table.sizeWidth: sizeHeading.width
            table.dateWidth: dateHeading.width
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: table.rowInset
            anchors.rightMargin: table.rowInset
            spacing: 12
            Global.SelectBox {
                Accessible.name: qsTr("Select all matching files")
                enabled: table.preview.filtered.length > 0
                readonly property int total: table.preview.count(table.preview.filtered)
                checkState: !total ? Qt.Unchecked : total === table.preview.filtered.length ? Qt.Checked : Qt.PartiallyChecked
                onClicked: table.preview.toggle(table.preview.filtered)
            }
            SortHeading { Layout.fillWidth: true; column: 0; text: qsTr("File name") }
            SortHeading { id: formatHeading; column: 1; text: qsTr("Format") }
            SortHeading { id: sizeHeading; column: 2; text: qsTr("Size") }
            SortHeading { id: dateHeading; visible: table.width >= 720; column: 3; text: qsTr("Date modified") }
            Heading { Layout.preferredWidth: 96; text: qsTr("Actions"); horizontalAlignment: Text.AlignHCenter }
        }
    }

    rowDelegate: ItemDelegate {
        id: row
        hoverEnabled: true
        required property var modelData
        width: ListView.view.width
        height: 48
        verticalPadding: 0
        horizontalPadding: table.rowInset
        highlighted: table.preview.selectedSet.has(modelData.url)
        background: Global.RoundedState {
            control: row
            color: row.highlighted ? Theme.secondaryContainer : "transparent"
        }
        Accessible.name: modelData.name
        onClicked: table.preview.toggle([modelData])
        contentItem: RowLayout {
            spacing: 12
            Global.SelectBox {
                rowPressed: row.pressed
                Accessible.name: qsTr("Select %1").arg(row.modelData.name)
                checked: row.highlighted
                onClicked: table.preview.toggle([row.modelData])
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 0
                spacing: 8
                Global.FileIcon {
                    // Rasterize the shape on the software renderer so ListView clips it at the footer.
                    layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
                    Layout.preferredWidth: 32; Layout.preferredHeight: 32
                    color: row.modelData.preset.tint
                    iconColor: Theme.presetGlyph(color)
                    icon: "../../assets/icons/" + row.modelData.preset.symbol + ".svg"
                }
                Label {
                    Layout.fillWidth: true
                    text: row.modelData.name
                    textFormat: Text.PlainText
                    Global.HoverTip { visible: pathHover.hovered; text: Neat.displayPath(row.modelData.url) }
                    HoverHandler { id: pathHover }
                    elide: Text.ElideMiddle
                    font.pixelSize: Theme.type.labelLarge
                }
            }
            Caption { Layout.preferredWidth: table.formatWidth; leftPadding: 8; text: row.modelData.ext.toUpperCase() || "—" }
            Caption { Layout.preferredWidth: table.sizeWidth; leftPadding: 8; text: table.preview.sizeLabel(row.modelData.size) }
            Caption {
                Layout.preferredWidth: table.dateWidth
                leftPadding: 8
                visible: table.width >= 720
                text: Qt.formatDate(new Date(row.modelData.mtime), "d MMM yyyy")
            }
            RowLayout {
                Layout.preferredWidth: 96
                spacing: 0
                RowAction {
                    text: qsTr("Show in folder")
                    icon.source: "../../assets/icons/folder.svg"
                    onClicked: FileTools.reveal(row.modelData.url)
                }
                RowAction {
                    text: qsTr("File details")
                    icon.source: "../../assets/icons/file-text.svg"
                    onClicked: {
                        details.title = row.modelData.name
                        description.text = Neat.displayPath(row.modelData.url) + "\n" + row.modelData.preset.name + " · " + table.preview.sizeLabel(row.modelData.size)
                        details.open()
                    }
                }
                RowAction {
                    text: qsTr("Exclude from results")
                    icon.source: "../../assets/icons/x.svg"
                    onClicked: table.preview.exclude(row.modelData.url)
                }
            }
        }
    }

    Global.Dialog {
        id: details
        implicitWidth: 360
        standardButtons: Dialog.Close
        contentItem: Label { id: description; font.pixelSize: Theme.type.labelLarge }
    }
}
