pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "." as Global

Global.CardPane {
    id: table
    readonly property alias listView: list
    property alias limitIndex: limit.currentIndex
    signal blankClicked
    required property var rows
    property int page: 0
    property bool busy: false
    property var pageSizes: [50, 200, 500]
    property string emptyText: qsTr("No matching files")
    property string totalText: ""
    property int minimumContentWidth: 0
    property bool pagerVisible: true
    property Component heading
    property Component rowDelegate

    readonly property int pageSize: Number(limit.currentText) || Number(pageSizes[0]) || 50
    readonly property int pages: Math.max(1, Math.ceil(rows.length / pageSize))
    readonly property var entries: rows.slice(page * pageSize, (page + 1) * pageSize)
    onPagesChanged: page = Math.min(page, pages - 1)
    onPageSizeChanged: {
        page = 0;
        pageLoadTimer.restart();
    }
    onPageChanged: pageLoadTimer.restart()
    onEntriesChanged: list.positionViewAtBeginning()

    Timer {
        id: pageLoadTimer
        interval: 400
    }

    horizontalPadding: 8
    verticalPadding: 4
    Material.background: Theme.panel
    Material.roundedScale: Material.LargeScale
    Material.elevation: 0

    component Caption: Label {
        font.pixelSize: Theme.type.labelMedium
        color: Theme.surfaceVariantText
        elide: Text.ElideRight
    }
    component SmallButton: Global.ActionToolButton {
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        icon.width: 16
        icon.height: 16
        Global.HoverTip {}
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        // Keep the header and list on one horizontal axis, outside the footer.
        Flickable {
            id: viewport
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            clip: true
            contentWidth: Math.max(width, table.minimumContentWidth)
            contentHeight: height
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.horizontal: Global.ScrollThumb {}

            Loader {
                id: headingLoader
                width: viewport.contentWidth
                sourceComponent: table.heading
            }
            ProgressBar {
                id: progress
                y: headingLoader.height
                x: viewport.contentX
                width: viewport.width
                implicitHeight: 3
                visible: pageLoadTimer.running || table.busy
                indeterminate: true
            }
            ListView {
                id: list
                y: headingLoader.height + (progress.visible ? progress.height : 0)
                width: viewport.contentWidth
                height: Math.max(0, viewport.height - y)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: table.entries
                delegate: table.rowDelegate
                TapHandler {
                    onTapped: point => {
                        if (list.indexAt(point.position.x + list.contentX, point.position.y + list.contentY) < 0)
                            table.blankClicked();
                    }
                }
                ScrollBar.vertical: Global.ScrollThumb {
                    parent: viewport
                    anchors.right: parent.right
                    y: list.y
                    height: list.height
                }
                Label {
                    x: viewport.contentX + (viewport.width - width) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !list.count
                    text: table.emptyText
                    color: Theme.surfaceVariantText
                    font.pixelSize: Theme.type.labelLarge
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            visible: table.pagerVisible
            Layout.preferredHeight: 52
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            spacing: 8
            Caption {
                Layout.fillWidth: true
                text: table.totalText
            }
            Caption {
                visible: table.width >= 600
                text: qsTr("Rows per page")
            }
            Global.ComboBox {
                id: limit
                Layout.preferredWidth: 80
                compact: true
                model: table.pageSizes
                Accessible.name: qsTr("Rows per page")
            }
            Caption {
                Layout.leftMargin: 12
                readonly property int total: table.rows.length
                text: qsTr("%1–%2 of %3").arg(total ? table.page * table.pageSize + 1 : 0).arg(table.page * table.pageSize + table.entries.length).arg(total)
            }
            SmallButton {
                text: qsTr("Previous page")
                icon.source: "../../assets/icons/arrow-left.svg"
                enabled: table.page > 0
                onClicked: table.page--
            }
            SmallButton {
                text: qsTr("Next page")
                icon.source: "../../assets/icons/arrow-right.svg"
                enabled: table.page + 1 < table.pages
                onClicked: table.page++
            }
        }
    }
}
