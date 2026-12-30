import QtQuick
import QtQuick.Controls
import QtQuick.Controls.impl as Impl
import QtQuick.Layouts
import "../../composables"

// Tinted icon, value and title. Used in the Hunt's summary strip.
RowLayout {
    id: stat
    property color accent: Theme.primary
    required property url symbol
    required property string value
    required property string title
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    spacing: 8
    Rectangle {
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        radius: Theme.radius(8)
        color: Qt.tint(Theme.surfaceContainer, Qt.alpha(stat.accent, 0.14))
        Impl.ColorImage {
            anchors.centerIn: parent
            source: stat.symbol
            sourceSize: Qt.size(16, 16)
            color: stat.accent
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0
        Label {
            Layout.fillWidth: true
            text: stat.value
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: stat.accent
            font.pixelSize: Theme.type.labelLarge
            font.weight: Font.DemiBold
        }
        Label {
            Layout.fillWidth: true
            text: stat.title
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.pixelSize: Theme.type.labelMedium
            color: Theme.surfaceVariantText
        }
    }
}
