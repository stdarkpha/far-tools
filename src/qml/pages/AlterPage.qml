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
import "../components/alter"
import "../utils/Rename.js" as Rename

Pane {
    id: alter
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

    readonly property var emptyPlan: ({
            changes: {},
            count: 0,
            conflicts: 0,
            target: "",
            copy: false
        })
    property var files: []
    property var only: [] // quick wheel selection; empty lists the folder
    property string root: ""
    property var listed: []
    property var selected: new Set()
    property var rules: Rename.defaults()
    property var plan: emptyPlan
    property string group: "all"
    property string scanError: ""
    property string ruleError: ""
    property string notice: ""
    property bool scanning: false
    property bool applying: false
    // Preview no longer matches the rules, so Rename waits for a new one.
    property bool stale: false
    property bool canRevert: AlterTools.canRevert()
    readonly property bool deep: rules.filters.enabled && rules.filters.subfolders
    readonly property bool busy: scanning || applying
    readonly property int activeRules: Object.values(rules).filter(r => r.enabled).length

    // Dropped URL waiting for Places to confirm it is a folder.
    property string dropped: ""
    function openDropped(url) {
        dropped = url.toString().replace(/([^/:])\/+$/, "$1");
        Places.scan(dropped);
    }
    Connections {
        target: Places
        function onScanned(location, folders) {
            if (!alter.dropped || location !== alter.dropped)
                return;
            alter.dropped = "";
            if (folders === "null")
                alter.notice = qsTr("Drop one readable folder, not a file.");
            else if (!alter.applying)
                alter.navigate(location);
        }
    }

    onLocationChanged: {
        if (!cache.ready)
            return;
        dropped = "";
        selected = new Set();
        only = [];
        scan();
    }
    onDeepChanged: if (cache.ready)
        scan()
    Component.onDestruction: cache.save()
    Global.PageState {
        id: cache
        key: "alter"
        locked: alter.applying
        open: intent => {
            const whole = intent.kind === "folders";
            alter.navigate(whole ? intent.urls[0] : intent.folder);
            search.clear();
            alter.only = whole ? [] : intent.urls;
            alter.scan();
        }
        capture: () => ({
                    only: alter.only,
                    history: alter.history,
                    cursor: alter.cursor,
                    files: alter.files,
                    root: alter.root,
                    scanError: alter.scanError,
                    scanning: alter.scanning,
                    selected: Array.from(alter.selected),
                    rules: alter.rules,
                    query: search.text,
                    auto: auto.checked,
                    tab: groups.currentIndex
                })
        apply: saved => {
            if (saved) {
                alter.cursor = 0;
                alter.history = saved.history;
                alter.cursor = saved.cursor;
                alter.only = saved.only ?? [];
                alter.rules = Object.assign(Rename.defaults(), saved.rules);
                alter.selected = new Set(saved.selected);
                auto.checked = saved.auto;
                groups.currentIndex = saved.tab;
                search.text = saved.query;
                alter.root = saved.root;
                alter.scanError = saved.scanError;
                alter.files = saved.files;
                alter.refresh();
            }
            // First visit, or the page closed before its listing arrived.
            if (!saved || saved.scanning)
                alter.scan();
        }
    }

    function scan() {
        scanning = true;
        AlterTools.scan(location.toString(), deep, JSON.stringify(only));
    }
    function touch() {
        stale = true;
        if (auto.checked)
            recompute.restart();
    }
    function refresh() {
        recompute.stop();
        stale = false;
        ruleError = "";
        try {
            const query = search.text.trim().toLowerCase();
            const next = Rename.visible(files, rules.filters, root).filter(f => f.name.toLowerCase().includes(query));
            // A new array sends the table back to its top.
            if (next.length !== listed.length || next.some((f, i) => f !== listed[i]))
                listed = next;
            plan = Rename.plan(listed, selected, files, rules, root, Date.now());
        } catch (e) {
            plan = emptyPlan;
            ruleError = e.message ?? String(e);
        }
    }
    function edit(key, values) {
        rules = Object.assign({}, rules, {
            [key]: Object.assign({}, rules[key], values)
        });
        touch();
    }
    function resetRules() {
        rules = Rename.defaults();
        touch();
    }
    function select(urls) {
        selected = new Set(urls);
        touch();
    }
    function rename() {
        applying = true;
        // Follow the new names. Old ones stay for Revert; the scan drops missing files.
        if (only.length && !plan.target)
            only = Array.from(new Set(only.concat(Object.entries(plan.changes).map(([url, c]) => url.slice(0, url.lastIndexOf("/") + 1) + encodeURIComponent(c.name)))));
        AlterTools.apply(JSON.stringify({
            files: Object.entries(plan.changes).map(([url, c]) => ({
                        url,
                        name: c.name,
                        dirs: c.dirs
                    })),
            target: plan.target,
            copy: plan.copy,
            expect: files.filter(f => f.url in plan.changes).map(f => ({
                        urls: [f.url],
                        size: f.size,
                        mtime: f.mtime
                    }))
        }));
    }

    Timer {
        id: recompute
        interval: 120
        onTriggered: alter.refresh()
    }
    Connections {
        target: AlterTools
        function onScanned(folder, deep, payload) {
            if (folder !== alter.location.toString() || deep !== alter.deep)
                return;
            const report = JSON.parse(payload);
            // Numbering follows this order, so img2 must come before img10.
            const key = f => `${f.url.slice(0, f.url.lastIndexOf("/") + 1)}${f.name}`.toLowerCase().replace(/\d+/g, d => d.padStart(16, "0"));
            alter.files = report.files.map(f => [key(f), f]).sort((a, b) => a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0).map(p => p[1]);
            alter.root = report.folders[0] ?? folder;
            alter.scanError = report.error ?? "";
            alter.scanning = false;
            const urls = new Set(alter.files.map(f => f.url));
            alter.selected = new Set(Array.from(alter.selected).filter(u => urls.has(u)));
            alter.refresh();
            cache.saveSoon();
        }
        function onFinished(payload) {
            alter.applying = false;
            alter.canRevert = AlterTools.canRevert();
            const result = JSON.parse(payload);
            if (result.stale) {
                staleDialog.open();
                return;
            }
            alter.notice = result.error ?? "";
            alter.scan();
        }
    }
    Global.StaleDialog {
        id: staleDialog
        onRescan: alter.scan()
    }
    Dialogs.FolderDialog {
        id: picker
        property bool destination: false
        title: destination ? qsTr("Choose destination folder") : qsTr("Choose folder")
        function pick(forDestination) {
            destination = forDestination;
            currentFolder = alter.location;
            open();
        }
        onAccepted: {
            if (destination)
                alter.edit("copyMove", {
                    path: selectedFolder.toString()
                });
            else
                alter.navigate(selectedFolder);
        }
    }
    Global.Dialog {
        visible: !!alter.notice
        title: qsTr("Could not finish")
        implicitWidth: 460
        standardButtons: Dialog.Close
        onClosed: alter.notice = ""
        contentItem: Label {
            text: alter.notice
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font.pixelSize: Theme.type.labelLarge
        }
    }

    component Caption: Label {
        font.pixelSize: Theme.type.labelMedium
        color: Theme.surfaceVariantText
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
    component Action: Global.Button {
        id: action
        Layout.preferredHeight: 32
        topInset: 0
        bottomInset: 0
        verticalPadding: 0
        horizontalPadding: 12
        font.pixelSize: Theme.type.labelMedium
        icon.width: 16
        icon.height: 16
        flat: true
        Global.PressFeedback {
            control: action
            pressedScale: 0.94
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.bottomMargin: 2
            spacing: 8
            Global.CompactField {
                id: search
                Layout.preferredWidth: alter.width >= 900 ? 200 : 128
                compact: true
                searchField: true
                hint: qsTr("Filter files")
                rightPadding: length ? 32 : 16
                onTextChanged: alter.touch()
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
                // The folder glyph fills more of its canvas than its neighbours; 14px looks the same size.
                icon.width: 14
                icon.height: 14
                onClicked: picker.pick(false)
            }
            NavButton {
                text: qsTr("Refresh")
                icon.source: "../assets/icons/sync-rounded.svg"
                enabled: !alter.busy
                onClicked: {
                    alter.only = [];
                    alter.scan();
                }
            }
            FolderBreadcrumb {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                selectable: false
                location: alter.location
                canGoBack: alter.cursor > 0
                canGoForward: alter.cursor + 1 < alter.history.length
                onBack: alter.cursor--
                onForward: alter.cursor++
                onReset: alter.navigate(alter.home)
                onNavigate: destination => alter.navigate(destination)
            }
            Global.Switch {
                id: auto
                checked: true
                Accessible.name: qsTr("Auto preview")
                onToggled: if (checked && alter.stale)
                    alter.refresh()
                Global.HoverTip {
                    text: qsTr("Auto preview")
                }
            }
        }

        SplitView {
            id: split
            property Global.LayoutMemory memory: Global.LayoutMemory {
                key: "alter-rows"
                view: split
            }
            Layout.fillWidth: true
            Layout.fillHeight: true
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

            SplitView {
                id: browser
                property Global.LayoutMemory memory: Global.LayoutMemory {
                    key: "alter"
                    view: browser
                }
                SplitView.preferredHeight: split.height * 0.48
                SplitView.minimumHeight: split.height * 0.22
                SplitView.maximumHeight: split.height * 0.78
                handle: PaneDivider {}
                DirectorySidebar {
                    visible: browser.width >= 496
                    SplitView.preferredWidth: browser.width * 0.22
                    SplitView.minimumWidth: 144
                    SplitView.maximumWidth: Math.min(360, browser.width - 352)
                    location: alter.location
                    onNavigate: destination => alter.navigate(destination)
                }
                ColumnLayout {
                    SplitView.fillWidth: true
                    SplitView.minimumWidth: 340
                    spacing: 4
                    RowLayout {
                        Layout.leftMargin: 8
                        spacing: 4
                        Title {
                            text: qsTr("Preview queue")
                        }
                        Caption {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.leftMargin: 4
                            text: qsTr("%1 items · %2 selected · %3 modified").arg(alter.listed.length).arg(table.selectedCount).arg(alter.plan.count)
                        }
                        Action {
                            text: qsTr("All")
                            Accessible.name: qsTr("Select all")
                            onClicked: alter.select(alter.listed.map(f => f.url))
                        }
                        Action {
                            text: qsTr("None")
                            Accessible.name: qsTr("Select none")
                            onClicked: alter.select([])
                        }
                        Action {
                            text: qsTr("Invert")
                            Accessible.name: qsTr("Invert selection")
                            onClicked: alter.select(alter.listed.map(f => f.url).filter(u => !alter.selected.has(u)))
                        }
                    }
                    DropArea {
                        id: drop
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 0
                        onEntered: drag => drag.accepted = !alter.applying && drag.hasUrls && drag.urls.length === 1 && !!(drag.supportedActions & Qt.CopyAction)
                        onDropped: event => {
                            alter.openDropped(event.urls[0]);
                            event.accept(Qt.CopyAction);
                        }
                        RenameTable {
                            id: table
                            anchors.fill: parent
                            rows: alter.listed
                            selected: alter.selected
                            plan: alter.plan
                            busy: alter.busy
                            emptyText: alter.scanning ? qsTr("Reading folder…") : alter.files.length ? qsTr("No matching files") : qsTr("No files here. Drop a folder to open it.")
                            onToggle: url => {
                                const next = new Set(alter.selected);
                                if (!next.delete(url))
                                    next.add(url);
                                alter.select(next);
                            }
                            onSelectAll: on => alter.select(on ? alter.listed.map(f => f.url) : [])
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radius(16)
                            color: Theme.primaryContainer
                            opacity: drop.containsDrag ? 1 : 0
                            visible: opacity > 0
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 400
                                    easing.type: Easing.OutCubic
                                }
                            }
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 24
                                Global.FolderIcon {
                                    id: dropIcon
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 56
                                    Layout.preferredHeight: 56
                                    color: Theme.primaryFill
                                    icon: Qt.resolvedUrl("../assets/icons/plus.svg")
                                    SequentialAnimation on scale {
                                        running: drop.containsDrag
                                        loops: Animation.Infinite
                                        NumberAnimation {
                                            from: 1
                                            to: 1.14
                                            duration: 480
                                            easing.type: Easing.InOutSine
                                        }
                                        NumberAnimation {
                                            from: 1.14
                                            to: 1
                                            duration: 1200
                                            easing.type: Easing.InOutSine
                                        }
                                        onStopped: dropIcon.scale = 1
                                    }
                                }
                                Label {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: qsTr("Release to open folder")
                                    font.pixelSize: Theme.type.titleMedium
                                    color: Theme.primaryContainerText
                                }
                            }
                        }
                    }
                }
            }

            Global.CardPane {
                SplitView.fillHeight: true
                padding: 8
                Material.background: Theme.panel
                Material.roundedScale: Material.LargeScale
                Material.elevation: 0
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8
                    RowLayout {
                        spacing: 8
                        Title {
                            Layout.leftMargin: 8
                            visible: alter.width >= 900
                            text: qsTr("Naming rules")
                        }
                        TabBar {
                            id: groups
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.preferredWidth: 0
                            Layout.preferredHeight: 32
                            Material.background: "transparent"
                            Material.elevation: 0
                            onCurrentIndexChanged: {
                                alter.group = Rename.tabs[currentIndex][0];
                                cards.contentY = 0;
                            }
                            Repeater {
                                model: Rename.tabs
                                Global.ModeTab {
                                    required property var modelData
                                    width: implicitWidth
                                    text: modelData[1].replace("&", "&&")
                                }
                            }
                        }
                        Caption {
                            text: qsTr("%1 Active").arg(alter.activeRules)
                            color: alter.activeRules ? Theme.primary : Theme.surfaceVariantText
                        }
                        Tool {
                            text: qsTr("Reset rules")
                            icon.source: "../assets/icons/history-line-duotone.svg"
                            onClicked: alter.resetRules()
                        }
                    }
                    Flickable {
                        id: cards
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 0
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        contentHeight: cardGrid.implicitHeight
                        ScrollBar.vertical: Global.ScrollThumb {}
                        GridLayout {
                            id: cardGrid
                            readonly property real cardWidth: Math.floor((cards.width - 12 - (columns - 1) * columnSpacing) / columns)
                            columns: Math.max(1, Math.min(4, Math.floor(cards.width / 270)))
                            columnSpacing: 8
                            rowSpacing: 8
                            Repeater {
                                model: Rename.schema
                                RuleCard {
                                    required property var modelData
                                    required property int index
                                    Layout.preferredWidth: cardGrid.cardWidth
                                    Layout.fillHeight: true
                                    visible: alter.group === "all" || alter.group === modelData.group
                                    rule: modelData
                                    number: index + 1
                                    values: alter.rules[modelData.key]
                                    onEdited: (field, value) => alter.edit(modelData.key, {
                                            [field]: value
                                        })
                                    onReset: alter.edit(modelData.key, Rename.defaults()[modelData.key])
                                    onBrowse: picker.pick(true)
                                }
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.leftMargin: 8
            spacing: 4
            Caption {
                readonly property string problem: alter.ruleError || (alter.plan.conflicts ? qsTr("%1 name conflicts").arg(alter.plan.conflicts) : "") || alter.scanError
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                textFormat: Text.PlainText
                text: problem || qsTr("%1 objects • %2 selected • %3 pending changes").arg(alter.listed.length).arg(table.selectedCount).arg(alter.plan.count)
                color: problem ? Theme.error : Theme.surfaceVariantText
            }
            Action {
                text: qsTr("Reset")
                enabled: !alter.applying
                onClicked: {
                    alter.resetRules();
                    alter.select([]);
                }
            }
            Action {
                text: qsTr("Revert")
                enabled: alter.canRevert && !alter.busy
                onClicked: {
                    alter.applying = true;
                    AlterTools.revert();
                }
                Global.HoverTip {
                    text: qsTr("Undo the last rename or move")
                }
            }
            Action {
                text: qsTr("Preview")
                enabled: alter.stale && !alter.busy
                onClicked: alter.refresh()
            }
            Action {
                flat: false
                text: (alter.plan.copy ? qsTr("Copy") : alter.plan.target ? qsTr("Move") : qsTr("Rename")) + (alter.plan.count ? " (" + alter.plan.count + ")" : "")
                icon.source: "../assets/icons/sparkles.svg"
                enabled: !alter.busy && !alter.stale && !alter.ruleError && alter.plan.count > 0 && !alter.plan.conflicts
                Material.background: Theme.primaryFill
                Material.foreground: enabled ? Theme.primaryText : Theme.disabledText
                icon.color: enabled ? Theme.primaryText : Theme.disabledText
                background.layer.enabled: false
                Material.elevation: 0
                onClicked: alter.rename()
            }
        }
    }
}
