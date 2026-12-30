import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import "../../composables"

// Pane with the card outline, drawn by the built-in palette and Custom.
Pane {
    id: card
    background: Rectangle {
        color: card.Material.backgroundColor
        radius: card.Material.roundedScale === Material.FullScale ? Theme.pill(height) : Theme.radius(card.Material.roundedScale)
        border.width: Theme.cardBorderWidth
        border.color: Theme.cardBorder
    }
}
