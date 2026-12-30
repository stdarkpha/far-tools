pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "." as Global

RowLayout {
    id: actions
    required property bool compact
    required property bool expanded
    property bool busy: false
    property bool bindingMode: false
    signal rescan
    signal addFolder
    signal clearFolders
    signal updateBinding
    signal exit
    signal toggle
    spacing: 4

    component ActionButton: Global.Button {
        id: action
        PressFeedback {
            control: action
            pressedScale: 0.92
        }
        Layout.preferredHeight: 28
        enabled: !actions.busy
        flat: true
        verticalPadding: 0
        topInset: 0
        bottomInset: 0
        leftPadding: 8
        rightPadding: 8
        icon.width: 16
        icon.height: 16
        font.pixelSize: Theme.type.labelMedium
        display: actions.compact ? AbstractButton.IconOnly : AbstractButton.TextBesideIcon
        Layout.preferredWidth: actions.compact ? 28 : implicitWidth
        HoverTip {}
    }

    ActionButton {
        text: qsTr("Rescan all")
        icon.source: "../../assets/icons/sync-rounded.svg"
        onClicked: actions.rescan()
    }
    ActionButton {
        text: actions.bindingMode ? qsTr("Update binding") : qsTr("Add folders")
        icon.source: actions.bindingMode ? "../../assets/icons/pencil.svg" : "../../assets/icons/folder-plus.svg"
        onClicked: actions.bindingMode ? actions.updateBinding() : actions.addFolder()
    }
    ActionButton {
        enabled: actions.bindingMode || !actions.busy
        text: actions.bindingMode ? qsTr("Exit") : qsTr("Clear folders")
        icon.source: actions.bindingMode ? "../../assets/icons/x.svg" : "../../assets/icons/trash.svg"
        icon.color: Material.foreground
        Material.foreground: actions.bindingMode ? Theme.surfaceText : Theme.error
        onClicked: actions.bindingMode ? actions.exit() : actions.clearFolders()
    }
    ActionToolButton {
        id: collapse
        pressedScale: 0.92
        Layout.preferredWidth: 28
        Layout.preferredHeight: 28
        padding: 0
        background: RoundedState {
            control: collapse
            radius: Theme.pill(height)
        }
        text: actions.expanded ? qsTr("Collapse breakdown") : qsTr("Expand breakdown")
        icon.source: "../../assets/icons/chevron-down.svg"
        // Chevron fills under half its viewBox; 24 matches other icons at 16.
        icon.width: 24
        icon.height: 24
        rotation: actions.expanded ? 180 : 0
        Behavior on rotation {
            NumberAnimation {
                duration: 400
                easing.type: Easing.OutCubic
            }
        }
        HoverTip {}
        onClicked: actions.toggle()
    }
}
