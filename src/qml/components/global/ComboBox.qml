pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import "../../utils"
import "." as Global
import "../../composables"

QQC.ComboBox {
    id: combo
    property bool compact: false
    implicitHeight: compact ? 32 : 40
    hoverEnabled: true
    font.pixelSize: compact ? Theme.type.labelMedium : Theme.type.labelLarge
    Material.foreground: Theme.surfaceText
    leftPadding: 16
    rightPadding: compact ? 32 : 36
    verticalPadding: 0
    // A filled M3 menu button instead of the editable combo's text-field outline.
    background: Rectangle {
        radius: Theme.pill(height)
        color: Qt.tint(Theme.surfaceContainerHigh, Utils.alpha(Theme.surfaceText, combo.hovered ? 0.08 : 0))
        border.width: combo.visualFocus || combo.popup.visible ? 2 : 0
        border.color: Theme.primary
    }
    contentItem: QQC.Label {
        text: combo.displayText
        font: combo.font
        color: Theme.surfaceText
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    indicator: Impl.ColorImage {
        x: combo.width - width - 12
        y: (combo.height - height) / 2
        source: "../../assets/icons/chevron-down.svg"
        sourceSize: combo.compact ? Qt.size(16, 16) : Qt.size(20, 20)
        color: combo.popup.visible ? Theme.primary : Theme.surfaceVariantText
        rotation: combo.popup.visible ? 180 : 0
        Behavior on rotation {
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutCubic
            }
        }
    }
    popup.y: height + 4
    popup.padding: 4
    popup.verticalPadding: 4
    popup.width: Math.max(width, 104)
    popup.background: Rectangle {
        radius: Theme.radius(16)
        color: Theme.menuSurface
        border.width: Theme.cardBorderWidth
        border.color: Theme.lineColor
    }
    delegate: Global.MenuItem {
        id: option
        required property int index
        width: ListView.view.width
        text: combo.textAt(index)
        rightPadding: 40
        Impl.ColorImage {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            visible: option.index === combo.currentIndex
            source: "../../assets/icons/check.svg"
            sourceSize: Qt.size(18, 18)
            color: Theme.primary
        }
        highlighted: combo.highlightedIndex === index
        Material.foreground: index === combo.currentIndex ? Theme.primary : Theme.surfaceText
    }
}
