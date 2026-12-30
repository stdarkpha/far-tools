import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.Material.impl
import "../../composables"

ToolButton {
    id: button
    display: AbstractButton.IconOnly
    property alias pressedScale: feedback.pressedScale
    // Stock ripple, except that Custom fills the button and follows its roundness.
    background: Ripple {
        implicitWidth: button.Material.touchTarget
        implicitHeight: button.Material.touchTarget
        readonly property bool square: !Theme.custom && button.contentItem.width <= button.contentItem.height
        x: (button.width - width) / 2
        y: (button.height - height) / 2
        width: square ? button.height / 2 : button.width
        height: square ? button.height / 2 : button.height
        clip: !square
        clipRadius: Theme.custom ? Theme.pill(height) : 0
        pressed: button.pressed
        anchor: button
        active: button.enabled && (button.down || button.visualFocus || button.hovered)
        color: button.Material.rippleColor
    }
    PressFeedback { id: feedback; control: button }
}
