import QtQuick.Controls as QQC
import QtQuick.Controls.Material
import "../../composables"

// Stock buttons are always pills; this one follows the Custom roundness.
QQC.Button {
    Material.roundedScale: Theme.custom ? Math.floor(Theme.pill(height - topInset - bottomInset)) : Material.FullScale
}
