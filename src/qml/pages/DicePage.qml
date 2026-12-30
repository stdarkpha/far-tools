pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import fartools
import "../composables"
import "../components/global" as Global
import "../components/dice"
import "../utils/Dice.js" as Dice

Pane {
    id: page
    property bool expanded: true
    leftPadding: expanded ? 4 : 16
    Behavior on leftPadding {
        Glide {}
    }
    rightPadding: 16
    topPadding: 0
    bottomPadding: 16
    Material.background: "transparent"

    property var folders: []
    property var files: []
    property var exclusions: ["_archive", "backup", "node_modules"]
    property var formats: ["psd", "ai", "png", "svg", "ttf", "eps", "pdf"]
    property var extensions: []
    property var picks: []
    property var history: []
    property bool scanning: false
    property string message: ""
    readonly property var pool: Dice.eligible(files, extensions, exclusions, search.text)
    readonly property var selected: new Set(picks.map(f => f.url))
    readonly property bool past: tabs.currentIndex === 1
    property int activeSlot: 0
    property int pendingSlot: -1
    property var pending: []
    readonly property var spotlight: picks[activeSlot] ?? reel.current
    function showSlot(slot) {
        activeSlot = slot;
        reel.center(pool.findIndex(f => f.url === picks[slot].url));
    }
    readonly property bool busy: scanning || Neat.scanning

    property bool wheelPick: false
    function scan(roots, pickOne = false) {
        if (Neat.scanning)
            return;
        wheelPick = pickOne;
        folders = roots;
        files = [];
        picks = [];
        message = "";
        scanning = roots.length > 0;
        if (scanning)
            FileTools.scan(JSON.stringify(roots), deep.checked);
        else
            FileTools.cancel();
    }
    function add(urls) {
        const roots = folders.slice();
        for (const url of urls) {
            const path = url.toString();
            if (path.startsWith("file:") && !roots.includes(path))
                roots.push(path);
        }
        if (folders.length !== roots.length)
            scan(roots);
    }
    Component.onDestruction: {
        cache.save();
        if (scanning)
            FileTools.cancel();
    }
    Global.PageState {
        id: cache
        key: "dice"
        locked: Neat.scanning || reel.rolling
        // The scan reports parent folders, so Rescan lists them whole.
        open: intent => {
            search.clear();
            page.extensions = [];
            tabs.currentIndex = 0;
            page.scan(intent.urls, true);
        }
        capture: () => ({
                    folders: page.folders,
                    files: page.files,
                    scanning: page.scanning,
                    exclusions: page.exclusions,
                    formats: page.formats,
                    extensions: page.extensions,
                    picks: page.picks,
                    history: page.history,
                    activeSlot: page.activeSlot,
                    position: Math.round(reel.position),
                    message: page.message,
                    query: search.text,
                    tab: tabs.currentIndex,
                    count: pickCount.value,
                    mode: mode.currentIndex,
                    duration: durationSlider.value,
                    deep: deep.checked,
                    avoid: avoid.checked,
                    autoOpen: autoOpen.checked
                })
        apply: saved => {
            if (!saved)
                return;
            // Before the folders: changing it with folders open rescans.
            deep.checked = saved.deep;
            avoid.checked = saved.avoid;
            autoOpen.checked = saved.autoOpen;
            mode.currentIndex = saved.mode;
            pickCount.value = saved.count;
            durationSlider.value = saved.duration;
            tabs.currentIndex = saved.tab;
            search.text = saved.query;
            page.exclusions = saved.exclusions;
            page.formats = saved.formats;
            page.extensions = saved.extensions;
            page.history = saved.history;
            page.folders = saved.folders;
            page.files = saved.files;
            // After the files: the reel drops picks missing from its pool.
            page.picks = saved.picks;
            page.activeSlot = saved.activeSlot;
            reel.center(saved.position);
            page.message = saved.message;
            // The page closed before its files arrived.
            if (saved.scanning)
                page.scan(saved.folders);
        }
    }
    Connections {
        target: FileTools
        function onScanned(report) {
            if (!page.scanning)
                return;
            const result = JSON.parse(report);
            page.scanning = false;
            page.folders = result.folders;
            for (const file of result.files) {
                const path = Neat.displayPath(file.url);
                file.directory = path.slice(0, path.lastIndexOf('/')) || '/';
                file.folder = file.directory.split('/').pop() || '/';
            }
            page.files = result.files;
            if (page.wheelPick) {
                page.wheelPick = false;
                const chosen = Dice.draw(page.pool, 1, mode.currentIndex, new Set());
                if (chosen.length)
                    page.pick(chosen[0]);
                else
                    page.message = qsTr("No eligible files in this selection.");
            }
            if (result.error)
                page.message = qsTr("Skipped %1 entries: %2").arg(result.skipped).arg(result.error);
            cache.saveSoon();
        }
        function onFailed(reason) {
            page.message = reason;
        }
    }
    function exclude(name) {
        const key = name.trim().toLowerCase();
        if (key && !exclusions.includes(key))
            exclusions = exclusions.concat(key);
    }
    function toggleExtension(ext) {
        if (!ext)
            extensions = [];
        else
            extensions = extensions.includes(ext) ? extensions.filter(e => e !== ext) : extensions.concat(ext);
    }
    function record(chosen) {
        const time = Qt.formatTime(new Date(), 'hh:mm:ss');
        history = chosen.map(file => ({
                    file,
                    time
                })).concat(history).slice(0, 40);
    }
    function pick(file) {
        picks = [file];
        record(picks);
        showSlot(0);
        options.close();
    }
    function openFile(file) {
        if (!Qt.openUrlExternally(file.url))
            message = qsTr("Could not open %1").arg(file.name);
    }
    function roll(slot) {
        if (reel.rolling)
            return;
        const single = slot >= 0;
        const candidates = single ? pool.filter(f => !selected.has(f.url)) : pool;
        const chosen = Dice.draw(candidates, single ? 1 : pickCount.value, mode.currentIndex, avoid.checked ? selected : new Set());
        if (!chosen.length)
            return;
        pending = chosen;
        pendingSlot = slot;
        reel.run(pool.findIndex(f => f.url === chosen[0].url));
    }
    function finishRoll() {
        const chosen = pending;
        activeSlot = pendingSlot < 0 ? 0 : pendingSlot;
        picks = pendingSlot < 0 ? chosen : picks.map((f, i) => i === pendingSlot ? chosen[0] : f);
        record(chosen);
        if (autoOpen.checked) {
            for (const file of chosen) {
                if (/^(png|jpe?g|webp|bmp|gif|svg|pdf|txt|psd|ai|eps|ttf|mp3|wav|mp4|mov)$/i.test(file.ext))
                    openFile(file);
                else
                    message = qsTr("Use Open for files outside the supported auto-open formats.");
            }
        }
    }
    function category(ext) {
        for (let i = 0; i < Neat.presets.count; ++i) {
            const preset = Neat.presets.get(i);
            if (preset.extensions.split(', ').includes(ext))
                return preset.name;
        }
        return qsTr("File");
    }
    function bytes(size) {
        return Qt.locale().formattedDataSize(size, 1, Locale.DataSizeTraditionalFormat);
    }
    Dialogs.FolderDialog {
        id: picker
        title: qsTr("Add folder")
        onAccepted: page.add([selectedFolder])
    }
    TextEdit {
        id: clipboard
        visible: false
    }
    DropArea {
        anchors.fill: parent
        onDropped: event => {
            if (event.hasUrls)
                page.add(event.urls);
        }
    }
    component Glide: NumberAnimation {
        duration: 400
        easing.type: Easing.InOutCubic
    }
    component Card: Global.CardPane {
        padding: 8
        Material.background: Theme.panel
        Material.roundedScale: Material.LargeScale
        Material.elevation: 0
    }
    component Caption: Label {
        color: Theme.surfaceVariantText
        font.pixelSize: Theme.type.labelMedium
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    component Title: Caption {
        color: Theme.surfaceText
        font.pixelSize: Theme.type.labelLarge
        font.weight: Font.DemiBold
    }
    component Tool: Global.ActionToolButton {
        width: 32
        height: 32
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        icon.width: 16
        icon.height: 16
        Global.HoverTip {}
    }
    component Chip: Global.Button {
        id: chip
        flat: true
        height: 32
        Layout.preferredHeight: 32
        topInset: 0
        bottomInset: 0
        horizontalPadding: 12
        verticalPadding: 0
        implicitWidth: implicitContentWidth + (icon.source.toString() ? 36 : 24)
        font.pixelSize: Theme.type.labelMedium
        icon.width: 16
        icon.height: 16
        Material.foreground: highlighted ? Theme.primaryContainerText : Theme.surfaceText
        background: Global.RoundedState {
            control: chip
            color: chip.highlighted ? Theme.primaryContainer : Theme.surfaceContainerHigh
            Behavior on color {
                ColorAnimation {
                    duration: 400
                }
            }
        }
        Global.PressFeedback {
            control: chip
            pressedScale: 0.94
        }
    }
    component Remove: Chip {
        id: removeChip
        required property string label
        text: label
        icon.source: "../assets/icons/x.svg"
        width: Math.min(180, implicitWidth)
        Global.HoverTip {
            text: qsTr("Remove %1").arg(removeChip.label)
        }
    }
    component Option: Row {
        property alias checked: toggle.checked
        property alias title: caption.text
        spacing: 4
        Global.Switch {
            id: toggle
            Accessible.name: caption.text
        }
        Caption {
            id: caption
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    component Tabs: TabBar {
        Material.background: "transparent"
        Layout.preferredHeight: 32
        Material.elevation: 0
    }

    Card {
        anchors.fill: parent
        padding: 0
        clip: true
        Material.roundedScale: Material.ExtraLargeScale
        // The reel paints the curved portion of the solid spotlight surface.
        Rectangle {
            x: reel.axis
            width: parent.width - x
            height: parent.height
            topRightRadius: Theme.radius(28)
            bottomRightRadius: Theme.radius(28)
            color: Theme.surfaceContainer
        }
        Rectangle {
            anchors.fill: parent
            z: 1
            radius: Theme.radius(28)
            color: "transparent"
            border.width: Theme.fromDesktop ? 0 : 1
            border.color: Theme.cardBorder
        }
        LightLeak {
            anchors.right: parent.right
            width: parent.width * 0.55
            height: parent.height
        }
        FileReel {
            id: reel
            width: parent.width * 0.46
            height: parent.height
            files: page.pool
            onFilesChanged: {
                const previous = page.picks[page.activeSlot];
                if (!previous) {
                    center(0);
                    return;
                }
                const eligible = new Set(files.map(f => f.url));
                page.picks = page.picks.filter(f => eligible.has(f.url));
                page.activeSlot = Math.max(0, page.picks.indexOf(previous));
                center(files.findIndex(f => f.url === page.picks[page.activeSlot]?.url));
            }
            milliseconds: Math.round(durationSlider.value * 1000)
            onTrigger: {
                if (page.pool.length)
                    page.roll(-1);
                else if (page.folders.length)
                    options.open();
                else
                    picker.open();
            }
            onLanded: page.finishRoll()
            onBrowse: file => {
                page.activeSlot = 0;
                page.picks = [file];
            }
        }
        ColumnLayout {
            id: info
            anchors.left: reel.right
            anchors.leftMargin: Math.min(88, parent.width * 0.07)
            anchors.right: parent.right
            anchors.rightMargin: 24
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12
            opacity: reel.rolling ? 0.42 : 1
            Behavior on opacity {
                Glide {}
            }
            enabled: !reel.rolling
            RowLayout {
                spacing: 12
                Global.FileIcon {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    visible: !!page.spotlight
                    ext: page.spotlight?.ext ?? ''
                }
                Title {
                    Layout.fillWidth: true
                    color: Theme.primary
                    text: page.spotlight ? page.spotlight.folder : qsTr("Dice")
                    font.pixelSize: Theme.type.titleMedium
                }
            }
            Title {
                Layout.fillWidth: true
                font.pixelSize: Math.max(24, Math.min(52, info.width * 0.103))
                font.weight: Font.Bold
                wrapMode: Text.Wrap
                maximumLineCount: 2
                text: page.spotlight?.name ?? (page.busy ? qsTr("Scanning…") : page.folders.length ? qsTr("No matches") : qsTr("Pick a file"))
                Global.HoverTip {
                    visible: titleHover.hovered && !!page.spotlight
                    text: page.spotlight ? Neat.displayPath(page.spotlight.url) : ''
                }
                HoverHandler {
                    id: titleHover
                }
            }
            Caption {
                Layout.fillWidth: true
                font.pixelSize: Theme.type.labelLarge
                wrapMode: Text.WordWrap
                text: page.spotlight ? [page.category(page.spotlight.ext), page.bytes(page.spotlight.size), Qt.formatDateTime(new Date(page.spotlight.mtime), 'dd MMM yyyy')].join('  ·  ') : page.emptyText
            }
            RowLayout {
                visible: !!page.spotlight
                spacing: 4
                Chip {
                    text: qsTr("Open")
                    onClicked: page.openFile(page.spotlight)
                }
                Tool {
                    text: qsTr("Reveal in file manager")
                    icon.source: "../assets/icons/folder-search.svg"
                    onClicked: FileTools.reveal(page.spotlight.url)
                }
                Tool {
                    text: qsTr("Copy paths")
                    icon.source: "../assets/icons/copy-outline.svg"
                    onClicked: {
                        clipboard.text = (page.picks.length ? page.picks : [page.spotlight]).map(f => Neat.displayPath(f.url)).join('\n');
                        clipboard.selectAll();
                        clipboard.copy();
                    }
                }
                Exclude {
                    folder: page.spotlight?.folder ?? ''
                }
            }
            RowLayout {
                visible: page.picks.length > 1
                spacing: 4
                Tool {
                    icon.source: "../assets/icons/arrow-left.svg"
                    text: qsTr("Previous pick")
                    onClicked: page.showSlot((page.activeSlot + page.picks.length - 1) % page.picks.length)
                }
                Caption {
                    text: (page.activeSlot + 1) + ' / ' + page.picks.length
                }
                Tool {
                    icon.source: "../assets/icons/arrow-right.svg"
                    text: qsTr("Next pick")
                    onClicked: page.showSlot((page.activeSlot + 1) % page.picks.length)
                }
                Tool {
                    text: qsTr("Re-roll this file")
                    icon.source: "../assets/icons/shuffle-variant.svg"
                    enabled: page.pool.some(f => !page.selected.has(f.url))
                    onClicked: page.roll(page.activeSlot)
                }
                Chip {
                    text: qsTr("Open all")
                    onClicked: page.picks.forEach(f => page.openFile(f))
                }
            }
            Chip {
                visible: !page.spotlight && !page.busy
                text: page.folders.length ? qsTr("Edit filters") : qsTr("Add folder")
                onClicked: {
                    if (!page.folders.length)
                        picker.open();
                    else {
                        tabs.currentIndex = search.text ? 2 : 0;
                        options.open();
                    }
                }
            }
        }
        Global.CardPane {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 16
            padding: 0
            leftPadding: 12
            rightPadding: 4
            Material.background: Theme.surfaceContainerHigh
            Material.roundedScale: Material.FullScale
            Material.elevation: 0
            RowLayout {
                Caption {
                    text: page.busy ? qsTr("Scanning…") : qsTr("%1 eligible").arg(page.pool.length)
                }
                Tool {
                    text: qsTr("Dice options")
                    icon.source: "../assets/icons/settings.svg"
                    enabled: !reel.rolling
                    onClicked: options.open()
                }
            }
        }
        RowLayout {
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: 12
            width: parent.width * 0.48
            visible: !!page.message
            Caption {
                Layout.fillWidth: true
                text: page.message
                color: Theme.error
                wrapMode: Text.Wrap
                maximumLineCount: 2
            }
            Tool {
                text: qsTr("Dismiss")
                icon.source: "../assets/icons/x.svg"
                onClicked: page.message = ""
            }
        }
    }
    Drawer {
        id: options
        edge: Qt.RightEdge
        width: Math.min(396, parent.width)
        height: parent.height
        leftPadding: 16
        rightPadding: 16
        dragMargin: 0
        modal: false
        dim: false
        focus: true
        Material.background: Theme.dialogSurface
        enter: Transition {
            Glide {}
        }
        exit: Transition {
            Glide {}
        }
        ColumnLayout {
            anchors.fill: parent
            spacing: 16
            RowLayout {
                Tabs {
                    id: tabs
                    Layout.fillWidth: true
                    Global.ModeTab {
                        text: qsTr("Option")
                    }
                    Global.ModeTab {
                        text: qsTr("History")
                    }
                    Global.ModeTab {
                        text: qsTr("Pool")
                    }
                }
                Tool {
                    text: qsTr("Close")
                    icon.source: "../assets/icons/x.svg"
                    onClicked: options.close()
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: tabs.currentIndex === 0
                contentHeight: controls.height
                clip: true
                ScrollBar.vertical: Global.ScrollThumb {}
                Column {
                    id: controls
                    width: parent.width - 8
                    spacing: 12
                    Title {
                        color: Theme.cardTitle
                        text: qsTr("Roll settings")
                    }
                    RowLayout {
                        width: parent.width
                        Caption {
                            Layout.fillWidth: true
                            text: qsTr("Picks")
                        }
                        SpinBox {
                            id: pickCount
                            from: 1
                            to: 12
                            value: 1
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: 112
                            Accessible.name: qsTr("Pick count")
                            font.pixelSize: Theme.type.labelMedium
                            background: Rectangle {
                                radius: Theme.pill(height)
                                color: Qt.tint(Theme.surfaceContainerHigh, Qt.alpha(Theme.surfaceText, pickCount.hovered ? 0.08 : 0))
                                border.width: pickCount.visualFocus ? 2 : 0
                                border.color: Theme.primary
                            }
                        }
                    }
                    Global.ComboBox {
                        id: mode
                        compact: true
                        width: parent.width
                        Accessible.name: qsTr("Random mode")
                        model: [qsTr("Pure Random"), qsTr("Balanced Folders"), qsTr("Newest First Bias")]
                    }
                    RowLayout {
                        width: parent.width
                        Caption {
                            text: qsTr("Roll duration")
                        }
                        Slider {
                            id: durationSlider
                            from: 0.5
                            to: 8
                            stepSize: 0.5
                            value: 2.5
                            Layout.fillWidth: true
                            Accessible.name: qsTr("Roll duration")
                        }
                        Title {
                            text: durationSlider.value.toFixed(1) + " s"
                        }
                    }

                    Flow {
                        width: parent.width
                        spacing: 8
                        Option {
                            id: deep
                            title: qsTr("Subfolders")
                            checked: true
                            onCheckedChanged: if (page.folders.length)
                                page.scan(page.folders)
                        }
                        Option {
                            id: avoid
                            title: qsTr("Avoid repeats")
                            checked: true
                        }
                        Option {
                            id: autoOpen
                            title: qsTr("Auto-open")
                        }
                    }

                    Title {
                        color: Theme.cardTitle
                        text: qsTr("Source folders")
                    }
                    Flow {
                        width: parent.width
                        spacing: 4
                        Chip {
                            text: qsTr("Add folder")
                            icon.source: "../assets/icons/folder-plus.svg"
                            onClicked: picker.open()
                        }
                        Repeater {
                            model: page.folders
                            Remove {
                                required property string modelData
                                label: Neat.displayPath(modelData)
                                text: label.replace(/\/$/, '').split('/').pop() || '/'
                                onClicked: page.scan(page.folders.filter(url => url !== modelData))
                            }
                        }
                        Tool {
                            visible: page.folders.length > 0
                            icon.source: "../assets/icons/sync-rounded.svg"
                            text: qsTr("Rescan folders")
                            onClicked: page.scan(page.folders)
                        }
                        Tool {
                            visible: page.folders.length > 0
                            icon.source: "../assets/icons/trash.svg"
                            text: qsTr("Clear sources")
                            onClicked: page.scan([])
                        }
                    }
                    Title {
                        color: Theme.cardTitle
                        text: qsTr("Extensions")
                    }
                    Flow {
                        width: parent.width
                        spacing: 4
                        Repeater {
                            model: [""].concat(page.formats)
                            Chip {
                                required property string modelData
                                text: modelData ? '.' + modelData : qsTr("All")
                                highlighted: modelData ? page.extensions.includes(modelData) : !page.extensions.length
                                onClicked: page.toggleExtension(modelData)
                            }
                        }
                        Global.CompactField {
                            compact: true
                            hint: qsTr("+ Extension")
                            onAccepted: {
                                const ext = text.trim().toLowerCase().replace(/^\./, '');
                                if (!ext || /[\s/]/.test(ext))
                                    return;
                                if (!page.formats.includes(ext))
                                    page.formats = page.formats.concat(ext);
                                if (!page.extensions.includes(ext))
                                    page.toggleExtension(ext);
                                clear();
                            }
                        }
                    }

                    Title {
                        color: Theme.cardTitle
                        text: qsTr("Excluded folders")
                    }
                    Flow {
                        width: parent.width
                        spacing: 4
                        Global.CompactField {
                            compact: true
                            hint: qsTr("Exclude folder")
                            onAccepted: {
                                page.exclude(text);
                                clear();
                            }
                        }
                        Repeater {
                            model: page.exclusions
                            Remove {
                                required property string modelData
                                label: modelData
                                onClicked: page.exclusions = page.exclusions.filter(e => e !== modelData)
                            }
                        }
                    }
                }
            }
            RowLayout {
                visible: tabs.currentIndex !== 0
                Global.CompactField {
                    id: search
                    Layout.fillWidth: true
                    visible: !page.past
                    compact: true
                    searchField: true
                    hint: qsTr("Search pool")
                    Keys.onEscapePressed: clear()
                }
                Caption {
                    text: page.past ? qsTr("%1 recent picks").arg(page.history.length) : qsTr("%1 of %2").arg(page.pool.length).arg(page.files.length)
                    Layout.fillWidth: page.past
                }
                Tool {
                    visible: page.past
                    text: qsTr("Clear history")
                    icon.source: "../assets/icons/trash.svg"
                    onClicked: page.history = []
                }
            }
            ListView {
                id: list
                visible: tabs.currentIndex !== 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: page.past ? page.history : page.pool
                ScrollBar.vertical: Global.ScrollThumb {}
                delegate: ItemDelegate {
                    id: row
                    required property var modelData
                    readonly property var file: modelData.file ?? modelData
                    readonly property bool picked: page.selected.has(file.url)
                    width: list.width
                    height: 56
                    horizontalPadding: 8
                    verticalPadding: 0
                    Accessible.name: file.name
                    onClicked: page.pick(file)
                    background: Global.RoundedState {
                        control: row
                        color: row.picked ? Theme.secondaryContainer : 'transparent'
                        Behavior on color {
                            ColorAnimation {
                                duration: 400
                            }
                        }
                    }
                    contentItem: RowLayout {
                        Global.FileIcon {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            ext: row.file.ext
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 0
                            Title {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: row.file.name
                                elide: Text.ElideMiddle
                            }
                            Caption {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: row.file.folder + ' · ' + (row.modelData.time ?? page.bytes(row.file.size))
                            }
                        }
                        Exclude {
                            visible: !page.past
                            folder: row.file.folder
                        }
                        Chip {
                            text: page.past ? qsTr("Restore") : qsTr("Open")
                            onClicked: page.past ? page.pick(row.file) : page.openFile(row.file)
                        }
                    }
                }
                Caption {
                    anchors.centerIn: parent
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    visible: !list.count
                    text: page.past ? qsTr("No rolls yet") : page.emptyText
                }
            }
        }
    }
    readonly property string emptyText: busy ? qsTr("Scanning folders…") : !folders.length ? qsTr("Drop folders here or choose Add folder") : qsTr("No files match your filters")
    component Exclude: Tool {
        required property string folder
        text: qsTr("Exclude folder: %1").arg(folder)
        icon.source: "../assets/icons/x.svg"
        onClicked: page.exclude(folder)
    }
}
