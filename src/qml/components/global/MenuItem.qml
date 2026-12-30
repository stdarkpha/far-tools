import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Controls.Material
import "../../composables"

QQC.MenuItem {
    id: entry
    hoverEnabled: true
    background: RoundedState {
        control: entry
        highlighted: entry.highlighted
        implicitWidth: 200
    }
    property bool destructive: false
    implicitHeight: 40
    horizontalPadding: 12
    verticalPadding: 4
    spacing: 12
    font.pixelSize: Theme.type.labelLarge
    icon.width: 16
    icon.height: 16
    icon.color: destructive ? Theme.error : Theme.surfaceVariantText
    Material.foreground: destructive ? Theme.error : Theme.surfaceText
}
