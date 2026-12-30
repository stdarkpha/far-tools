import QtQuick
import QtQuick.Controls
import QtCore

// One pane or panel's layout, kept in layout.ini. Written only on user action.
QtObject {
    id: memory
    required property string key
    property SplitView view: null
    readonly property Settings store: Settings {
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/FarTools/layout.ini"
        category: memory.key
        property var split
        property var value // reads back from the ini as a string
    }
    function flag(fallback: bool): bool {
        return store.value === undefined ? fallback : String(store.value) === "true";
    }
    property Connections drag: Connections {
        target: memory.view
        function onResizingChanged() {
            if (memory.view.resizing)
                return;
            memory.store.split = memory.view.saveState();
            memory.pin();
        }
    }
    // Assigning drops size bindings such as `width * 0.22`, which would
    // otherwise undo the user's position on the next window resize.
    function pin() {
        const side = view.orientation === Qt.Horizontal ? "preferredWidth" : "preferredHeight";
        for (const pane of Array.from(view.contentChildren))
            if (pane.SplitView[side] >= 0)
                pane.SplitView[side] = pane.SplitView[side];
    }
    Component.onCompleted: if (view && store.split && view.restoreState(store.split))
        pin()
}
