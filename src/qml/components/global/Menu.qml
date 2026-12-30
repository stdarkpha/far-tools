import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Controls.Material as Style
import "../../composables"

QQC.Menu {
    implicitWidth: Math.max(208, implicitContentWidth + horizontalPadding * 2)
    padding: 4
    verticalPadding: 4
    margins: 8
    Style.Material.elevation: 0
    delegate: MenuItem {}

    // The stock menu background uses the dialog palette and has no outline.
    background: Rectangle {
        radius: Theme.radius(16)
        color: Theme.menuSurface
        border.width: Theme.lineWidth
        border.color: Theme.lineColor
    }
}
