import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../composables"
import "../components/global" as Global

// Shown for every feature not yet ported. Pane = M3 surface container.
Item {
    Global.CardPane {
        anchors.fill: parent
        anchors.margins: 16
        anchors.topMargin: 0
        Material.elevation: 0
        Material.roundedScale: Material.ExtraLargeScale
        Material.background: Theme.panel

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 8
            Label {
                Layout.alignment: Qt.AlignHCenter
                text: Navigation.currentItem.label
                font.pixelSize: Theme.type.headlineMedium
            }
            Label {
                Layout.alignment: Qt.AlignHCenter
                text: "Not migrated yet"
                font.pixelSize: Theme.type.bodySmall
                color: Theme.surfaceVariantText
            }
        }
    }
}
