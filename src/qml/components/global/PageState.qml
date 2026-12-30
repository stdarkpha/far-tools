import QtQuick
import QtQuick.Controls
import fartools
import "../../composables"

// Restores a page from PageCache behind a preloader, and writes it back.
// The page calls save() from its own onDestruction, before releasing anything.
Rectangle {
    id: root
    required property string key
    required property var capture // () => object
    required property var apply // (object or null) => void
    property bool ready: false
    property bool busy: false // still building the restored view
    property bool closed: false
    property var open: null // (intent) => void, for a quick wheel selection
    property bool locked: false // a running job; the intent waits for it
    onLockedChanged: intake.restart()
    onReadyChanged: intake.restart()
    Connections {
        target: Navigation
        function onIntentChanged() {
            intake.restart();
        }
    }
    // After the current handlers, so a finishing job cannot overwrite the new scan.
    Timer {
        id: intake
        interval: 0
        onTriggered: {
            const intent = Navigation.intent;
            if (!root.ready || root.locked || !root.open || intent?.feature !== root.key)
                return;
            Navigation.intent = null;
            root.open(intent);
        }
    }

    function save() {
        if (ready && !closed)
            PageCache.save(key, JSON.stringify(capture()));
    }
    // Once the current handlers finish. A timer dies with the page; Qt.callLater
    // would still run and overwrite the file with a half-destroyed page.
    function saveSoon() {
        soon.restart();
    }
    Timer {
        id: soon
        interval: 0
        onTriggered: root.save()
    }

    anchors.fill: parent
    z: 100
    radius: Theme.radius(16)
    color: Theme.surface
    opacity: !ready || busy ? 1 : 0
    visible: opacity > 0
    Behavior on opacity {
        NumberAnimation {
            duration: 200
        }
    }
    Component.onCompleted: PageCache.load(key)

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        onWheel: wheel => wheel.accepted = true
    }
    BusyIndicator {
        anchors.centerIn: parent
        running: root.visible
    }
    Connections {
        target: PageCache
        function onLoaded(key, data) {
            if (key !== root.key || root.ready)
                return;
            const initial = JSON.stringify(root.capture());
            try {
                root.apply(data ? JSON.parse(data) : null);
            } catch (e) {
                console.warn("Could not restore", key, e);
                // Undo whatever was applied before the failure.
                root.apply(JSON.parse(initial));
                root.apply(null);
            }
            root.ready = true;
        }
    }
    Connections {
        target: Qt.application
        function onAboutToQuit() {
            root.save();
            root.closed = true;
            PageCache.flush();
        }
    }
}
