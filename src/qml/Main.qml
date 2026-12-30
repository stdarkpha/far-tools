import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import Qt.labs.platform as Platform
import fartools
import "components/layout" as Layout
import "composables"

// Persistent window: never recreated, so the compositor keeps its position.
// Everything visible lives in App.qml, which is hot-swapped in debug builds.
// Editing THIS file needs a restart.
ApplicationWindow {
    id: win

    visible: !QuickTools.startHidden()
    width: 800
    height: 600
    minimumWidth: 800
    minimumHeight: 520
    title: "FarTools"
    readonly property bool ownBar: theme.settings.titleBar
    flags: ownBar ? Qt.Window | Qt.FramelessWindowHint : Qt.Window
    // showMinimized() forgets that a frameless window was maximized.
    property bool wasMaximized: false
    property int lastVisibility: Window.Windowed
    onVisibilityChanged: {
        if (visibility === Window.Maximized) {
            wasMaximized = true;
        } else if (visibility === Window.Windowed) {
            if (lastVisibility === Window.Minimized && wasMaximized)
                Qt.callLater(showMaximized);
            else
                wasMaximized = false;
        }
        lastVisibility = visibility;
    }

    // Hot-reloaded App.qml loads its own Theme singleton; follow that one.
    readonly property var theme: holder.current?.theme ?? Theme
    Material.theme: win.theme.dark ? Material.Dark : Material.Light
    Material.accent: win.theme.primary
    Material.primary: win.theme.primary
    Material.background: win.theme.surface
    color: theme.window
    Material.foreground: win.theme.surfaceText

    Item {
        id: holder
        anchors.fill: parent
        // Windows hangs a maximized framed window past the screen edges by its border.
        // ponytail: measured from the width, so a side taskbar hides it; then ask DWM.
        anchors.margins: win.ownBar && win.visibility === Window.Maximized ? Math.max(0, (win.width - Screen.width) / 2) : 0
        property var current: null
    }

    // A frameless window has no resize border of its own.
    Repeater {
        model: [Qt.LeftEdge, Qt.RightEdge, Qt.TopEdge, Qt.BottomEdge, Qt.TopEdge | Qt.LeftEdge, Qt.TopEdge | Qt.RightEdge, Qt.BottomEdge | Qt.LeftEdge, Qt.BottomEdge | Qt.RightEdge]
        MouseArea {
            required property int modelData
            required property int index
            readonly property int grip: index < 4 ? 4 : 8
            readonly property bool sideways: modelData & (Qt.LeftEdge | Qt.RightEdge)
            readonly property bool upright: modelData & (Qt.TopEdge | Qt.BottomEdge)
            visible: win.ownBar && win.visibility === Window.Windowed
            x: modelData & Qt.RightEdge ? win.width - width : 0
            y: modelData & Qt.BottomEdge ? win.height - height : 0
            width: sideways ? grip : win.width
            height: upright ? grip : win.height
            cursorShape: !upright ? Qt.SizeHorCursor : !sideways ? Qt.SizeVerCursor : index === 4 || index === 7 ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
            onPressed: win.startSystemResize(modelData)
        }
    }

    // On a broken edit the old UI stays and the error is logged.
    function swap(url) {
        const c = Qt.createComponent(url);
        if (c.status !== Component.Ready) {
            console.error("hot reload failed:\n" + c.errorString());
            return;
        }
        const o = c.createObject(holder);
        if (!o) {
            console.error("hot reload: createObject failed");
            return;
        }
        o.anchors.fill = holder;
        if (holder.current)
            holder.current.destroy();
        holder.current = o;
    }

    function restore() {
        wheel.hide();
        if (wasMaximized)
            showMaximized();
        else
            show();
        raise();
        requestActivate();
    }
    onClosing: close => {
        if (tray.available) {
            close.accepted = false;
            hide();
        } else {
            Qt.exit(0);
        }
    }
    Platform.SystemTrayIcon {
        id: tray
        visible: false
        icon.source: "qrc:/qml/assets/icon.png"
        tooltip: win.title
        onActivated: reason => {
            if (reason === Platform.SystemTrayIcon.Trigger || reason === Platform.SystemTrayIcon.DoubleClick)
                win.restore();
            else if (reason === Platform.SystemTrayIcon.MiddleClick)
                QuickTools.preview();
        }
        menu: Platform.Menu {
            Platform.MenuItem {
                text: qsTr("Show %1").arg(win.title)
                onTriggered: win.restore()
            }
            Platform.MenuItem {
                text: qsTr("Quick wheel")
                onTriggered: QuickTools.preview()
            }
            Platform.MenuSeparator {}
            Platform.MenuItem {
                text: qsTr("Quit")
                onTriggered: Qt.exit(0)
            }
        }
    }
    property bool grouping: false
    function notify(feature, message) {
        if (tray.supportsMessages)
            tray.showMessage(feature, message);
        else
            tray.tooltip = feature + ": " + message;
    }
    Connections {
        target: Organizer
        function onGrouped(json) {
            win.grouping = false;
            const result = JSON.parse(json);
            if (result.stale) {
                win.notify("Neat", qsTr("Selection changed. Select the items again."));
                return;
            }
            let message = result.total === undefined ? "" : (result.moving ? qsTr("Files moved: %1 of %2.") : qsTr("Files copied: %1 of %2.")).arg(result.done).arg(result.total);
            if (result.skipped)
                message += " " + qsTr("Existing files skipped: %1.").arg(result.skipped);
            win.notify("Neat", result.error ? message + " " + result.error : message);
        }
    }
    Connections {
        target: Swap
        function onQuickFinished(message) {
            win.notify("Swap", message);
        }
    }
    property var wheel: null
    Component {
        id: fallbackWheel
        Layout.QuickWheel {}
    }
    function createWheel() {
        // Keep the optional KDE import out of the main window's dependency tree.
        if (QuickTools.layerSupported()) {
            const component = Qt.createComponent("components/layout/LayerWheel.qml");
            if (component.status === Component.Ready)
                wheel = component.createObject(win);
            if (!wheel)
                console.warn("Using frameless quick wheel:", component.errorString());
        }
        if (!wheel)
            wheel = fallbackWheel.createObject(win);
        wheel.launch.connect(intent => {
            if (intent.count && intent.feature === "neat") {
                if (Neat.busy || win.grouping) {
                    win.notify("Neat", qsTr("Neat is already busy. Try again when it finishes."));
                    return;
                }
                win.grouping = true;
                Organizer.group(JSON.stringify({
                    expect: intent.expect,
                    layout: intent.action,
                    categories: Neat.categoryNames(),
                    fallback: qsTr("Others"),
                    moving: intent.moving
                }));
                return;
            }
            if (intent.count && intent.feature === "swap") {
                Swap.quick(intent);
                return;
            }
            win.restore();
            holder.current?.launch(intent);
        });
        wheel.visibleChanged.connect(() => {
            if (!wheel.visible && !wheel.pending && !tray.available && !win.visible)
                win.restore();
        });
    }
    Shortcut {
        sequence: "Alt+\u0060"
        autoRepeat: false
        onActivated: QuickTools.preview()
    }
    Connections {
        target: QuickTools
        function onSelectionReady(json) {
            const input = JSON.parse(json);
            if (input.kind === "restore")
                win.restore();
            else
                wheel.present(input);
        }
    }
    Component.onCompleted: {
        Qt.application.name = win.title;
        Qt.application.displayName = win.title;
        // Our own buttons must not start off a small screen.
        width = Math.max(minimumWidth, Math.min(width, Screen.width, Screen.desktopAvailableWidth));
        height = Math.max(minimumHeight, Math.min(height, Screen.height, Screen.desktopAvailableHeight));
        tray.visible = true;
        createWheel();
        swap("App.qml");
        QuickTools.start();
    }

    Timer {
        interval: 400
        running: win.visible && Dev.enabled()
        repeat: true
        onTriggered: {
            const url = Dev.poll();
            if (url !== "")
                win.swap(url);
        }
    }
}
