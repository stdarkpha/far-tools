import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

Global.Button {
    id: action
    Layout.preferredHeight: 32
    topInset: 0
    bottomInset: 0
    verticalPadding: 0
    leftPadding: 12
    rightPadding: 12
    spacing: 4
    font.pixelSize: Theme.type.labelMedium
    icon.width: 16
    icon.height: 16
    icon.color: Material.foreground
    Material.background: Theme.surfaceContainerHigh
    Material.foreground: Theme.surfaceText
    Material.elevation: 0
    Global.PressFeedback {
        control: action
        pressedScale: 0.94
    }
}
