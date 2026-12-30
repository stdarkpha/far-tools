import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../composables"

// Divider, then label on the left and controls on the right (stacked when narrow).
ColumnLayout {
    id: row
    required property string title
    property string hint
    default property alias content: slot.data
    Layout.fillWidth: true
    spacing: 8

    MenuSeparator {
        Layout.fillWidth: true
        padding: 0
        contentItem: Rectangle {
            implicitHeight: 1
            color: Theme.outlineVariant
        }
    }
    GridLayout {
        Layout.topMargin: 8
        Layout.bottomMargin: 8
        columns: row.width >= 640 ? 2 : 1
        columnSpacing: 24
        rowSpacing: 12

        ColumnLayout {
            Layout.alignment: Qt.AlignTop
            Layout.fillWidth: true
            Layout.preferredWidth: 220
            Layout.maximumWidth: row.width >= 640 ? 220 : row.width
            spacing: 4
            Label {
                Layout.fillWidth: true
                text: row.title
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.type.labelLarge
                font.weight: Font.DemiBold
            }
            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: row.hint
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.type.bodySmall
                color: Theme.surfaceVariantText
            }
        }
        ColumnLayout {
            id: slot
            Layout.alignment: Qt.AlignTop
            Layout.fillWidth: true
            spacing: 8
        }
    }
}
