pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import QtQuick.Layouts
import "../../composables"
import "." as Global

CheckBox {
    id: box
    property bool rowPressed: false
    Global.PressFeedback { id: feedback; control: box; pressed: box.pressed || box.rowPressed }
    Layout.preferredWidth: 32; Layout.preferredHeight: 32
    padding: 0
    hoverEnabled: true
    background: Global.RoundedState { control: box; radius: Theme.pill(height) }

    // The stock indicator cannot tint the mark separately from the fill.
    indicator: Rectangle {
        anchors.centerIn: parent
        implicitWidth: 16; implicitHeight: 16
        radius: Math.min(5, Theme.radius(4)) // rounder reads as a radio button
        color: box.checkState === Qt.Unchecked ? "transparent" : Theme.primaryFill
        border.width: box.checkState === Qt.Unchecked ? 2 : 0
        border.color: box.enabled ? Theme.surfaceVariantText : Theme.disabledText
        scale: feedback.factor
        Behavior on color {
            ColorAnimation { duration: 400; easing.type: Easing.InOutCubic }
        }

        Impl.ColorImage {
            anchors.centerIn: parent
            visible: box.checkState === Qt.Checked
            source: "../../assets/icons/check.svg"
            sourceSize: Qt.size(14, 14)
            color: Theme.primaryText
        }
        Rectangle {
            anchors.centerIn: parent
            visible: box.checkState === Qt.PartiallyChecked
            width: 8; height: 2; radius: 1
            color: Theme.primaryText
        }
    }
}
