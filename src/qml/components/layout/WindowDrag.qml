import QtQuick
import "../../composables"

// Empty title bar space: drag moves the window, double click maximizes it.
// Declare it first, so buttons above it keep their presses.
Item {
    id: area
    anchors.fill: parent
    enabled: Theme.settings.titleBar
    readonly property Window win: Window.window
    DragHandler {
        target: null
        onActiveChanged: {
            if (active)
                area.win.startSystemMove();
        }
    }
    TapHandler {
        onDoubleTapped: area.win.visibility === Window.Maximized ? area.win.showNormal() : area.win.showMaximized()
    }
}
