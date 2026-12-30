pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

Global.FolderPanel {
    id: breakdown
    required property ScannedFiles preview
    modeText: Neat.deepScan ? qsTr("Deep scan") : qsTr("Surface scan")
    modeHint: qsTr("Toggle include subfolders")
    onConfigure: Neat.scan(Neat.pending, !Neat.deepScan)
    onRescan: Neat.scan(Neat.pending, Neat.deepScan)
    onOpenFailed: message => Neat.notice = message
    property real fillProgress: 0
    SequentialAnimation {
        id: fillPills
        PropertyAction { target: breakdown; property: "fillProgress"; value: 0 }
        PauseAnimation { duration: 150 }
        NumberAnimation {
            target: breakdown; property: "fillProgress"
            to: 1; duration: 400
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.25, 0.1, 0.25, 1, 1, 1]
        }
    }
    Component.onCompleted: if (expanded) fillPills.start()
    onExpandedChanged: {
        if (expanded) fillPills.restart()
        else fillPills.stop()
    }
    statistics: ColumnLayout {
        id: body
        spacing: 8
        // Reveal the entire bar without resizing its individual segments.
        Item {
            visible: breakdown.preview.files.length > 0
            Layout.alignment: Qt.AlignLeft
            Layout.preferredWidth: body.width * breakdown.fillProgress
            Layout.preferredHeight: 20
            clip: true
            RowLayout {
                width: body.width
                spacing: 4
                Repeater {
                    model: breakdown.preview.categories
                    delegate: Global.Button {
                        id: pill
                        required property var modelData
                        required property int index
                        readonly property bool active: breakdown.preview.categoryIndex === index
                        visible: modelData.entries.length > 0
                        Layout.fillWidth: true
                        Layout.minimumWidth: 12
                        Layout.preferredWidth: modelData.entries.length * Layout.minimumWidth
                        Layout.preferredHeight: 20
                        padding: 0
                        topInset: 0; bottomInset: 0
                        hoverEnabled: true
                        text: modelData.title
                        display: AbstractButton.IconOnly
                        Accessible.checkable: true
                        Accessible.checked: active
                        Global.HoverTip { text: pill.active ? qsTr("Show all files") : pill.text }
                        onClicked: breakdown.preview.categoryIndex = active ? -1 : index
                        background: Item {
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: pill.hovered || pill.visualFocus ? 8 : pill.active ? 6 : 4
                                radius: height / 2
                                color: pill.modelData.preset.tint
                                opacity: breakdown.preview.categoryIndex < 0 || pill.active || pill.hovered ? 1 : 0.45
                                Behavior on height { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                                Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }
            }
        }
        ListView {
            id: totals
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            clip: true
            orientation: ListView.Horizontal
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.horizontal: Global.ScrollThumb {}
            model: breakdown.preview.categories
            delegate: RowLayout {
                id: category
                required property var modelData
                width: Math.max(156, totals.width / totals.count)
                height: 40
                spacing: 8
                Global.FolderIcon {
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28
                    color: category.modelData.preset.tint
                    iconColor: Theme.presetGlyph(color)
                    icon: "../../assets/icons/" + category.modelData.preset.symbol + ".svg"
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Label {
                        Layout.fillWidth: true
                        text: category.modelData.title
                        font.pixelSize: Theme.type.labelLarge
                        elide: Text.ElideRight
                    }
                    Label {
                        text: breakdown.preview.sizeLabel(category.modelData.size)
                        font.pixelSize: Theme.type.bodySmall
                        color: Theme.surfaceVariantText
                    }
                }
                Label {
                    Layout.rightMargin: 16
                    text: category.modelData.entries.length
                    font.pixelSize: Theme.type.labelMedium
                    color: Theme.primary
                }
            }
        }
    }
}
