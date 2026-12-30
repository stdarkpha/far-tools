pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import fartools
import "../../composables"
import "../global"

CardPane {
    id: sidebar
    property url location
    signal navigate(url destination)
    horizontalPadding: 4
    verticalPadding: 6
    Material.background: Theme.panel
    Material.roundedScale: Material.LargeScale
    Material.elevation: 0

    readonly property var shortcuts: ({
            home: [qsTr("Home"), "house"],
            desktop: [qsTr("Desktop"), "monitor"],
            documents: [qsTr("Documents"), "file-text"],
            downloads: [qsTr("Downloads"), "download"],
            pictures: [qsTr("Pictures"), "image"],
            videos: [qsTr("Videos"), "video"],
            music: [qsTr("Music"), "music"]
        })

    Timer {
        running: sidebar.visible
        triggeredOnStart: true
        repeat: true
        interval: 5000
        onTriggered: Places.refresh()
    }

    // Only visible branches occupy rows. The same URL can occur under several roots.
    ListModel {
        id: rows
    }
    property var cache: new Map()
    property var pending: new Set()

    function scan(path) {
        if (pending.has(path))
            return;
        pending.add(path);
        Places.scan(path);
    }

    function loadRoots() {
        if (!Places.snapshot)
            return;
        const places = JSON.parse(Places.snapshot);
        rows.clear();
        cache.clear();
        for (const folder of places.folders) {
            const shortcut = shortcuts[folder.kind];
            rows.append({
                group: "folders",
                title: shortcut[0],
                symbol: shortcut[1],
                path: folder.url,
                depth: 0,
                expanded: false
            });
            scan(folder.url);
        }
        for (const drive of places.drives) {
            const symbol = drive.path === "/" ? "monitor" : (drive.removable ? "usb" : "hard-drive");
            rows.append({
                group: "devices",
                title: drive.name || qsTr("File System"),
                symbol,
                path: drive.url,
                depth: 0,
                expanded: false
            });
            scan(drive.url);
        }
    }

    function removeBranch(index) {
        const depth = rows.get(index).depth;
        let end = index + 1;
        while (end < rows.count && rows.get(end).depth > depth)
            ++end;
        if (end > index + 1)
            rows.remove(index + 1, end - index - 1);
    }

    function showChildren(index) {
        removeBranch(index);
        const {
            path,
            group,
            depth
        } = rows.get(index);
        const result = cache.get(path);
        const children = result === undefined ? undefined : JSON.parse(result);
        if (!children?.length) {
            const title = children === undefined ? qsTr("Loading…") : children === null ? qsTr("Unavailable") : qsTr("No subfolders");
            rows.insert(index + 1, {
                group,
                title,
                symbol: "",
                path: "",
                depth: depth + 1,
                expanded: false
            });
            return;
        }
        rows.insert(index + 1, children.map(child => ({
                    group,
                    title: child.name,
                    symbol: "folder",
                    path: child.url,
                    depth: depth + 1,
                    expanded: false
                })));
    }

    function toggle(index) {
        const {
            path,
            expanded
        } = rows.get(index);
        rows.setProperty(index, "expanded", !expanded);
        if (expanded) {
            removeBranch(index);
            return;
        }
        showChildren(index);
        scan(path);
        sidebar.navigate(path);
    }

    // Defer until the bridge finishes notifying, and cancel automatically on page unload.
    Timer {
        id: reloadRoots
        interval: 0
        running: true
        onTriggered: sidebar.loadRoots()
    }
    Connections {
        target: Places
        function onUpdated() {
            reloadRoots.restart();
        }
        function onScanned(path, result) {
            if (!sidebar.pending.delete(path))
                return;
            if (sidebar.cache.get(path) === result)
                return;
            sidebar.cache.set(path, result);
            for (let i = rows.count - 1; i >= 0; --i) {
                const row = rows.get(i);
                if (row.expanded && row.path === path)
                    sidebar.showChildren(i);
            }
        }
    }

    ListView {
        id: tree
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollThumb {}
        model: rows

        section.property: "group"
        section.delegate: Column {
            required property string section
            width: tree.width
            MenuSeparator {
                width: tree.width
                horizontalPadding: 12
                visible: parent.section === "devices"
            }
            NavSection {
                leftPadding: 12
                text: parent.section === "devices" ? qsTr("Devices") : qsTr("Quick access")
            }
        }
        delegate: NavItem {
            id: entry
            required property int index
            required property string path
            required property string title
            required property string symbol
            required property int depth
            required property bool expanded
            readonly property url destination: path
            width: tree.width
            // Let ListView position siblings as each clipped child opens or closes.
            property real reveal: 1
            height: depth ? 32 * reveal : 36
            clip: reveal < 1
            opacity: reveal
            ListView.onAdd: if (depth) {
                reveal = 0;
                expand.start();
            }
            ListView.onRemove: if (depth) {
                expand.stop();
                ListView.delayRemove = true;
                collapse.start();
            }
            NumberAnimation {
                id: expand
                target: entry
                property: "reveal"
                to: 1
                duration: 400
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                id: collapse
                target: entry
                property: "reveal"
                to: 0
                duration: 400
                easing.type: Easing.InOutCubic
                onFinished: entry.ListView.delayRemove = false
            }
            verticalPadding: 4
            leftPadding: 12 + Math.min(depth * 12, tree.width / 3)
            rightPadding: 32
            spacing: 8
            font.pixelSize: Theme.type.bodySmall
            text: title
            enabled: !!path && index >= 0 && !ListView.delayRemove
            icon.source: symbol ? "../../assets/icons/" + symbol + ".svg" : ""
            icon.color: highlighted ? Theme.primaryContainerText : Theme.surfaceVariantText
            icon.width: 16
            icon.height: 16
            highlighted: enabled && sidebar.location === destination
            HoverTip {
                text: Neat.displayPath(entry.destination)
            }
            Accessible.description: expanded ? qsTr("Collapse folder") : qsTr("Expand folder")
            onClicked: sidebar.toggle(index)

            Impl.ColorImage {
                visible: entry.enabled
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                source: "../../assets/icons/chevron-down.svg"
                sourceSize: Qt.size(16, 16)
                color: entry.icon.color
                rotation: entry.expanded ? 0 : -90
                Behavior on rotation {
                    NumberAnimation {
                        duration: 400
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }
}
