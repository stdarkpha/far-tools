import QtQuick
import QtQuick.Controls as QQC
import "../../composables"

// Material's 52x32 track drawn at 39x24, borderless; the hit area keeps the 32px control height.
QQC.Switch {
    id: control
    implicitWidth: 40
    implicitHeight: 32
    padding: 0
    indicator.scale: 0.75

    Binding {
        target: control.indicator
        property: "border.width"
        value: 0
    }
    // Without the outline the stock unchecked track vanishes into the surface.
    Binding {
        target: control.indicator
        property: "color"
        value: control.checked ? Theme.switchFill : Qt.alpha(Theme.surfaceText, 0.16)
        when: !control.checked || control.enabled
    }
}
