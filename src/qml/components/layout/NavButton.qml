import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

// Round icon button for the path bar and anything sharing its row.
Global.Button {
    Layout.preferredWidth: 32
    Layout.preferredHeight: 32
    Material.background: Theme.surfaceContainerHigh
    Material.foreground: Theme.surfaceText
    Material.elevation: 0
    display: AbstractButton.IconOnly
    icon.width: 18
    icon.height: 18
    topInset: 0
    bottomInset: 0
    leftPadding: 0
    rightPadding: 0
    verticalPadding: 0
    Global.HoverTip {}
}
