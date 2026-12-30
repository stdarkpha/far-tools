pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../composables"
import "../global" as Global

// Minimize, maximize and close, in place of the system's title bar.
Row {
    id: buttons
    readonly property Window win: Window.window
    readonly property bool maximized: win?.visibility === Window.Maximized
    visible: Theme.settings.titleBar

    component WindowButton: Global.ActionToolButton {
        width: 40
        height: 40
        icon.width: 18
        icon.height: 18
        icon.color: Theme.surfaceVariantText
        Global.HoverTip {}
    }
    WindowButton {
        text: qsTr("Minimize")
        icon.source: "../../assets/icons/window-minimize.svg"
        onClicked: buttons.win.showMinimized()
    }
    WindowButton {
        text: buttons.maximized ? qsTr("Restore") : qsTr("Maximize")
        icon.source: buttons.maximized ? "../../assets/icons/window-restore.svg" : "../../assets/icons/window-maximize.svg"
        onClicked: buttons.maximized ? buttons.win.showNormal() : buttons.win.showMaximized()
    }
    WindowButton {
        text: qsTr("Close")
        icon.source: "../../assets/icons/x.svg"
        onClicked: buttons.win.close()
    }
}
