pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import "../../composables"
import "../../utils"

TextField {
    id: field
    property string hint
    property color fillColor: Theme.surfaceContainerHigh
    property bool searchField: false
    property url leadingIcon: searchField ? "../../assets/icons/search.svg" : ""
    property bool compact: false
    implicitHeight: compact ? 32 : 40
    hoverEnabled: true
    implicitWidth: 120
    leftPadding: leadingIcon.toString() ? (compact ? 32 : 44) : 16
    rightPadding: 16
    topPadding: 0
    bottomPadding: 0
    font.pixelSize: compact ? Theme.type.labelMedium : Theme.type.labelLarge
    color: Theme.surfaceText
    Material.accent: Theme.primary
    selectionColor: Theme.primaryContainer
    selectedTextColor: Theme.primaryContainerText
    Accessible.name: hint

    // A fixed hint avoids Material's floating label overlapping the leading icon.
    background: Item {
        Rectangle {
            anchors.fill: parent
            radius: Theme.pill(height)
            border.width: field.activeFocus ? 2 : 0
            border.color: Theme.primary
            color: Qt.tint(field.fillColor, field.activeFocus ? Utils.alpha(Theme.primary, 0.12) : Utils.alpha(Theme.surfaceText, field.hovered ? 0.08 : 0))
            Behavior on color {
                ColorAnimation {
                    duration: 400
                    easing.type: Easing.OutCubic
                }
            }
        }
        Impl.ColorImage {
            anchors.left: parent.left
            anchors.leftMargin: field.compact ? 12 : 16
            anchors.verticalCenter: parent.verticalCenter
            source: field.leadingIcon
            sourceSize: field.compact ? Qt.size(16, 16) : Qt.size(20, 20)
            color: field.activeFocus ? Theme.primary : Theme.surfaceVariantText
        }
        Label {
            anchors.fill: parent
            anchors.leftMargin: field.leftPadding
            anchors.rightMargin: field.rightPadding
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            visible: !field.length && !field.preeditText
            text: field.hint
            font: field.font
            color: Theme.surfaceVariantText
        }
    }
}
