pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import "../../composables"
import "." as Global

TabButton {
    id: tab
    hoverEnabled: true
    implicitHeight: 32
    verticalPadding: 0
    horizontalPadding: 12
    font.pixelSize: Theme.type.labelMedium
    background: Global.RoundedState {
        control: tab
    }
}
