pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Material
import "../../composables"

// One-of-many pills, used for the settings tabs and short option lists.
// Wraps when narrow, and each option can be disabled.
Flow {
    id: segmented
    required property var model // [{ text, enabled? }]
    property int current: 0
    spacing: 4

    Repeater {
        model: segmented.model
        ActionButton {
            required property var modelData
            required property int index
            readonly property bool selected: segmented.current === index
            height: 32
            text: modelData.text
            enabled: modelData.enabled ?? true
            Material.background: selected ? Theme.primaryContainer : "transparent"
            Material.foreground: selected ? Theme.primaryContainerText : Theme.surfaceText
            Accessible.checkable: true
            Accessible.checked: selected
            onClicked: segmented.current = index
        }
    }
}
