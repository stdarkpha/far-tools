pragma ComponentBehavior: Bound
import QtQuick
import QtCore
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import fartools
import "../composables"
import "../components/global" as Global
import "../components/layout"
import "../components/space"

Pane {
    id: space
    property bool expanded: true
    leftPadding: expanded ? 4 : 16
    Behavior on leftPadding {
        NumberAnimation {
            duration: 400
            easing.type: Easing.InOutCubic
        }
    }
    rightPadding: 16
    topPadding: 0
    bottomPadding: 16
    Material.background: "transparent"

    readonly property url home: StandardPaths.writableLocation(StandardPaths.HomeLocation)
    property var history: [home.toString()]
    property int cursor: 0
    readonly property url location: history[cursor]
    function navigate(url) {
        if (location.toString() === url.toString())
            return;
        history = history.slice(0, cursor + 1).concat(url.toString());
        cursor++;
    }

    property var items: []
    property bool scanning: false
    property int skipped: 0
    property string scanError: ""
    property string selected: ""
    property string pointed: ""
    property int view: 3 // treemap, breakdown, split, cluster
    property int tier: 0
    property bool measured: false
    property bool places: true
    property var inside: ({}) // reports of folders opened in the cluster, by URL
    property var progress: ({
            done: 0,
            total: 0
        })

    readonly property var shown: {
        const query = search.text.trim().toLowerCase();
        return items.filter(i => i.name.toLowerCase().includes(query));
    }
    readonly property var tableRows: {
        const gb = 1024 ** 3;
        const range = [[0, Infinity], [20 * gb, Infinity], [5 * gb, 20 * gb], [0, 5 * gb]][tier];
        // `items` arrives largest first.
        return shown.filter(i => i.size >= range[0] && i.size < range[1]);
    }
    readonly property real total: items.reduce((sum, i) => sum + i.size, 0)
    readonly property string emptyText: scanning ? qsTr("Measuring folder…") : !measured ? qsTr("Press the check button to measure this folder") : items.length ? qsTr("No matching items") : qsTr("Nothing measured here")

    function bytes(size) {
        return Qt.locale().formattedDataSize(size, 1, Locale.DataSizeTraditionalFormat);
    }
    function toggle(url) {
        selected = selected === url ? "" : url;
    }
    function reset() {
        stop();
        items = [];
        selected = "";
        pointed = "";
        skipped = 0;
        scanError = "";
        measured = false;
        inside = {};
    }
    // `only` limits the scan to a quick wheel selection.
    function scan(only = []) {
        reset();
        progress = {
            done: 0,
            total: 0
        };
        scanning = true;
        SpaceTools.scan(location.toString(), JSON.stringify(only));
    }
    function stop() {
        SpaceTools.cancel();
        scanning = false;
    }
    // The cluster shows what is in the selected folder. Reuses the one scanner, idle by then.
    function peek() {
        if (scanning || !cache.ready)
            return;
        SpaceTools.cancel();
        if (view === 3 && !inside[selected] && items.some(i => i.dir && i.url === selected))
            SpaceTools.scan(selected, "[]");
    }
    onSelectedChanged: peek()
    onViewChanged: peek()
    onLocationChanged: if (cache.ready)
        reset()
    Component.onDestruction: {
        cache.save();
        SpaceTools.cancel();
    }
    Global.PageState {
        id: cache
        key: "space"
        open: intent => {
            const whole = intent.kind === "folders";
            space.navigate(whole ? intent.urls[0] : intent.folder);
            search.clear();
            space.scan(whole ? [] : intent.urls);
        }
        capture: () => ({
                    history: space.history,
                    cursor: space.cursor,
                    items: space.items,
                    inside: space.inside,
                    skipped: space.skipped,
                    scanError: space.scanError,
                    measured: space.measured,
                    selected: space.selected,
                    view: space.view,
                    tier: space.tier,
                    places: space.places,
                    query: search.text,
                    legend: legendSwitch.checked
                })
        apply: saved => {
            if (!saved)
                return;
            space.cursor = 0;
            space.history = saved.history;
            space.cursor = saved.cursor;
            space.view = saved.view;
            space.places = saved.places;
            tiers.currentIndex = saved.tier;
            search.text = saved.query;
            legendSwitch.checked = saved.legend;
            space.skipped = saved.skipped;
            space.scanError = saved.scanError;
            space.inside = saved.inside;
            space.items = saved.items;
            space.selected = saved.selected;
            space.measured = saved.measured;
        }
    }

    Connections {
        target: SpaceTools
        function onProgress(folder, done, total) {
            if (folder === space.location.toString() && space.scanning)
                space.progress = {
                    done,
                    total
                };
        }
        function onScanned(folder, payload) {
            const main = space.scanning && folder === space.location.toString();
            if (!main && (space.scanning || folder !== space.selected))
                return;
            const report = JSON.parse(payload);
            report.items.forEach((item, rank) => item.rank = rank);
            if (!main) {
                space.inside = Object.assign({}, space.inside, {
                    [folder]: report
                });
                return;
            }
            space.items = report.items;
            space.skipped = report.skipped;
            space.scanError = report.error ?? "";
            space.measured = true;
            // An empty or failed scan keeps the folders at hand.
            if (space.items.length)
                space.places = false;
            space.scanning = false;
            cache.save();
        }
    }
    Dialogs.FolderDialog {
        id: picker
        title: qsTr("Choose folder")
        onAccepted: space.navigate(selectedFolder)
    }

    component Caption: Label {
        font.pixelSize: Theme.type.labelMedium
        color: Theme.surfaceVariantText
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    component Title: Label {
        color: Theme.cardTitle
        font.pixelSize: Theme.type.labelLarge
        font.weight: Font.Medium
    }
    component Tool: Global.ActionToolButton {
        Layout.preferredWidth: 40
        Layout.preferredHeight: 40
        icon.width: 16
        icon.height: 16
        Global.HoverTip {}
    }
    component PlacesToggle: Tool {
        // Same glyph size as the app sidebar's toggle.
        icon.width: 24
        icon.height: 24
        text: space.places ? qsTr("Hide quick access") : qsTr("Show quick access")
        icon.source: space.places ? "../assets/icons/panel-left-close.svg" : "../assets/icons/panel-left-open.svg"
        onClicked: space.places = !space.places
    }
    component Views: Row {
        Repeater {
            model: [[qsTr("Cluster"), "bubble-chart", 3], [qsTr("Treemap"), "dashboard", 0], [qsTr("Breakdown"), "rows", 1], [qsTr("Split"), "split", 2]]
            Tool {
                id: choice
                required property var modelData
                readonly property bool current: space.view === modelData[2]
                width: 32
                height: 32
                text: modelData[0]
                icon.source: "../assets/icons/" + modelData[1] + ".svg"
                icon.color: current ? Theme.secondaryContainerText : Theme.surfaceVariantText
                background: Global.RoundedState {
                    control: choice
                    color: choice.current ? Theme.secondaryContainer : "transparent"
                }
                Accessible.checkable: true
                Accessible.checked: current
                onClicked: space.view = modelData[2]
            }
        }
    }
    component Card: Global.CardPane {
        padding: 8
        Material.background: Theme.panel
        Material.roundedScale: Material.LargeScale
        Material.elevation: 0
    }
    component Tabs: TabBar {
        Layout.preferredHeight: 32
        Material.background: "transparent"
        Material.elevation: 0
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 3 // 3 + progress bar + 3 = 10px, same gap as Neat

        RowLayout {
            spacing: 8
            Global.CompactField {
                id: search
                Layout.preferredWidth: space.width >= 900 ? 200 : 128
                compact: true
                searchField: true
                hint: qsTr("Filter items")
                rightPadding: length ? 32 : 16
                Keys.onEscapePressed: clear()
                Tool {
                    anchors.right: parent.right
                    width: 32
                    height: 32
                    icon.width: 14
                    icon.height: 14
                    visible: search.length > 0
                    text: qsTr("Clear filter")
                    icon.source: "../assets/icons/x.svg"
                    onClicked: search.clear()
                }
            }
            NavButton {
                text: qsTr("Browse")
                icon.source: "../assets/icons/folder-search.svg"
                // The folder glyph fills more of its canvas than the check; 14px looks the same size.
                icon.width: 14
                icon.height: 14
                onClicked: picker.open()
            }
            FolderBreadcrumb {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                selectable: false
                location: space.location
                canGoBack: space.cursor > 0
                canGoForward: space.cursor + 1 < space.history.length
                onBack: space.cursor--
                onForward: space.cursor++
                onReset: space.navigate(space.home)
                onNavigate: destination => space.navigate(destination)
            }
            NavButton {
                Layout.leftMargin: -4 // same 4px gap as the breadcrumb's own select button
                text: space.scanning ? qsTr("Stop") : qsTr("Scan folder")
                icon.source: space.scanning ? "../assets/icons/x.svg" : "../assets/icons/check.svg"
                icon.color: Theme.primaryText
                Material.background: Theme.primaryFill
                Material.foreground: Theme.primaryText
                onClicked: space.scanning ? space.stop() : space.scan()
            }
        }

        ProgressBar {
            Layout.fillWidth: true
            Layout.preferredHeight: 4
            // Stays indeterminate until the first child is done.
            indeterminate: space.scanning && !space.progress.done
            value: space.progress.done / (space.progress.total || 1)
            opacity: space.scanning ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: 400
                }
            }
        }

        SplitView {
            id: browser
            property Global.LayoutMemory memory: Global.LayoutMemory {
                key: "space"
                view: browser
            }
            Layout.fillWidth: true
            Layout.fillHeight: true
            property real reveal: space.places ? 1 : 0
            Behavior on reveal {
                NumberAnimation {
                    duration: 400
                    easing.type: Easing.InOutCubic
                }
            }
            // The divider shrinks with the panel, so neither end of the slide jumps.
            handle: PaneDivider {
                reveal: browser.reveal
            }
            DirectorySidebar {
                // Slides from the width on screen, which may have been dragged.
                property real openWidth: 0
                onWidthChanged: if (browser.reveal === 1)
                    openWidth = width
                visible: browser.width >= 640 && browser.reveal > 0
                opacity: browser.reveal
                clip: browser.reveal < 1
                SplitView.preferredWidth: browser.width * 0.22
                SplitView.minimumWidth: browser.reveal === 1 ? 144 : 0
                SplitView.maximumWidth: browser.reveal === 1 ? 360 : openWidth * browser.reveal
                location: space.location
                onNavigate: destination => space.navigate(destination)
            }
            SplitView {
                id: split
                property Global.LayoutMemory memory: Global.LayoutMemory {
                    key: "space-rows"
                    view: split
                }
                SplitView.fillWidth: true
                SplitView.minimumWidth: 320
                orientation: Qt.Vertical
                // PaneDivider only handles side-by-side panes.
                handle: Item {
                    id: divider
                    implicitHeight: 12
                    HoverHandler {
                        id: dividerHover
                        cursorShape: Qt.SplitVCursor
                    }
                    SeparatorGrip {
                        anchors.centerIn: parent
                        rotation: 90
                        containerHeight: divider.width
                        active: dividerHover.hovered || divider.SplitHandle.pressed
                    }
                }

                Card {
                    visible: space.view !== 1
                    SplitView.preferredHeight: split.height * 0.6
                    SplitView.minimumHeight: split.height * 0.28
                    SplitView.fillHeight: space.view !== 2
                    opacity: visible ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 400
                        }
                    }
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 4
                        RowLayout {
                            Layout.leftMargin: 8
                            spacing: 8
                            PlacesToggle {
                                visible: browser.width >= 640
                            }
                            Title {
                                text: space.view === 3 ? qsTr("Cluster") : qsTr("Treemap")
                            }
                            Caption {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: (space.view === 3 ? qsTr("%1 bubbles · %2").arg(cluster.tiles.length) : qsTr("%1 blocks · %2").arg(treemap.tiles.length)).arg(space.bytes(treemap.total))
                            }
                            Caption {
                                visible: space.view !== 3
                                text: qsTr("Legend")
                            }
                            Global.Switch {
                                id: legendSwitch
                                visible: space.view !== 3
                                checked: false
                                Accessible.name: qsTr("Legend")
                            }
                            Views {}
                        }
                        Treemap {
                            id: treemap
                            visible: space.view !== 3
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            items: space.shown
                            settled: browser.reveal === 0 || browser.reveal === 1
                            selected: space.selected
                            hovered: space.pointed
                            emptyText: space.emptyText
                            legend: legendSwitch.checked
                            onHover: url => space.pointed = url
                            onToggle: url => space.toggle(url)
                        }
                        Cluster {
                            id: cluster
                            visible: space.view === 3
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            items: space.shown
                            folder: decodeURIComponent(space.location.toString().replace(/\/+$/, "").split("/").pop()) || "/"
                            total: space.total
                            picked: space.items.find(i => i.url === space.selected) ?? null
                            reports: space.inside
                            emptyText: space.emptyText
                            onToggle: url => space.toggle(url)
                        }
                    }
                }

                ColumnLayout {
                    visible: space.view === 1 || space.view === 2
                    SplitView.fillHeight: true
                    SplitView.minimumHeight: Math.max(176, split.height * 0.18)
                    spacing: 4
                    opacity: visible ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 400
                        }
                    }
                    RowLayout {
                        Layout.leftMargin: 8
                        spacing: 8
                        PlacesToggle {
                            visible: space.view === 1 && browser.width >= 640
                        }
                        Title {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            elide: Text.ElideRight
                            text: qsTr("Space Breakdown")
                        }
                        Tabs {
                            id: tiers
                            Layout.preferredWidth: 288
                            onCurrentIndexChanged: space.tier = currentIndex
                            Repeater {
                                model: [qsTr("All"), qsTr("≥ 20 GB"), qsTr("5–20 GB"), qsTr("< 5 GB")]
                                Global.ModeTab {
                                    required property string modelData
                                    text: modelData
                                }
                            }
                        }
                        // The treemap header is hidden in this view.
                        Views {
                            visible: space.view === 1
                        }
                    }
                    BreakdownTable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 0
                        rows: space.tableRows
                        selection: space.selected
                        pointed: space.pointed
                        total: space.total
                        emptyText: space.emptyText
                        onHover: url => space.pointed = url
                        onToggle: url => space.toggle(url)
                    }
                }
            }
        }

        Caption {
            visible: space.skipped > 0 || !!space.scanError
            Layout.topMargin: 5
            Layout.fillWidth: true
            Layout.leftMargin: 8
            color: Theme.error
            text: qsTr("%1 skipped · %2").arg(space.skipped).arg(space.scanError)
        }
    }
}
