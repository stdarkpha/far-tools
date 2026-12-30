import QtQuick
import QtQuick.Templates as T
import QtQuick.Controls.Material.impl
import "../../composables"
import "../../utils"

// Stock delegate and tab ripples clip to a square even on rounded surfaces.
Rectangle {
    id: layerBackground
    required property T.AbstractButton control
    property bool highlighted: false
    radius: Theme.radius(12)
    color: "transparent"

    Ripple {
        anchors.fill: parent
        clip: true
        clipRadius: layerBackground.radius
        anchor: layerBackground.control
        pressed: layerBackground.control.pressed
        active: layerBackground.control.enabled && (layerBackground.highlighted
            || layerBackground.control.hovered || layerBackground.control.visualFocus || layerBackground.control.down)
        color: Utils.alpha(Theme.surfaceText, 0.08)
    }
}
