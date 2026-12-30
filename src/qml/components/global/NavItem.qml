import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import "../../composables"

ItemDelegate {
    id: entry
    height: 40
    verticalPadding: 4
    leftPadding: 16
    font.pixelSize: Theme.type.labelLarge

    Material.foreground: highlighted ? Theme.primaryContainerText : Theme.surfaceText

    // Material's disabled text is already translucent, too faint for thin labels.
    opacity: enabled ? 1 : 0.6
    Binding {
        target: entry.contentItem
        property: "color"
        value: Theme.surfaceVariantText
        when: !entry.enabled
    }

    background: RoundedState {
        control: entry
        radius: Theme.pill(height)
        color: entry.highlighted ? Theme.primaryContainer : "transparent"

        Behavior on color {
            ColorAnimation { duration: 400; easing.type: Easing.InOutCubic }
        }
    }
}
