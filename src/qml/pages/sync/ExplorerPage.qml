pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import fartools
import "../../composables"
import "../../utils"
import "../../components/global" as Global
import "../../components/layout" as LayoutControls
import "../../components/sync"

ColumnLayout {
    id: explorer
    required property var binding
    signal back
    signal updated(var item)
    property var history: ['']
    property int cursor: 0
    readonly property string folder: history[cursor] ?? ''
    property var entries: []
    property var selected: new Set()
    property var clipboard: null
    property var pendingMove: null
    property bool invalidateClipboard: false
    property string selectionAnchor: ""
    property var contextEntry: null
    property string phase: ''
    property string issue: ''
    readonly property bool busy: phase !== ''
    readonly property bool writing: busy && phase !== 'list'
    readonly property bool hashing: [6, 7].includes(controls.sortIndex)
    readonly property bool shortcuts: visible && !busy && !pendingMove && !browser.dragging && !controls.editing && !creation.visible && !confirmation.visible && !picker.visible && !context.visible && !staleDialog.visible && !createMenu.visible && !blankMenu.visible
    readonly property var rows: {
        const query = controls.query.toLowerCase().trim();
        const order = controls.sortIndex;
        const key = ['name', 'size', 'mtime', 'hash', 'source'][order >> 1];
        const direction = order % 2 ? -1 : 1;
        return entries.filter(e => e.name.toLowerCase().includes(query)).sort((a, b) => {
            if (a.dir !== b.dir)
                return a.dir ? -1 : 1;
            const diff = typeof a[key] === 'string' ? a[key].localeCompare(b[key]) : a[key] - b[key];
            return diff * direction || a.name.localeCompare(b.name);
        });
    }
    spacing: 12
    NumberAnimation on opacity {
        from: 0
        to: 1
        duration: 400
        easing.type: Easing.OutCubic
    }
    property var saved: null
    function capture() {
        return {
            history,
            cursor,
            entries,
            // A write or listing was still running: list again on return.
            partial: busy,
            issue,
            query: controls.query,
            sort: controls.sortIndex,
            mode: mode.currentIndex,
            selected: Array.from(selected),
            // Cut would later move whatever sits at those paths by then.
            clipboard: clipboard?.action === 'copy' ? clipboard : null
        };
    }
    Component.onCompleted: {
        if (!saved) {
            run('list');
            return;
        }
        const state = saved;
        cursor = 0;
        history = state.history;
        cursor = state.cursor;
        controls.sortIndex = state.sort;
        controls.query = state.query;
        mode.currentIndex = state.mode;
        clipboard = state.clipboard;
        issue = state.issue;
        entries = state.entries;
        selected = new Set(state.selected);
        if (state.partial)
            run('list');
    }
    Component.onDestruction: ExplorerTools.cancel()

    function visit(path) {
        if (path === folder || writing)
            return;
        history = history.slice(0, cursor + 1).concat([path]);
        travel(cursor + 1);
    }
    function travel(index) {
        cursor = index;
        controls.query = '';
        run('list');
    }
    function sort(index) {
        const reload = hashing !== [6, 7].includes(index);
        controls.sortIndex = index;
        if (reload)
            run('list');
    }
    // What the listing showed, so a write can tell that the disk moved on.
    function listed(paths) {
        const wanted = new Set(paths);
        return entries.filter(e => wanted.has(e.path)).map(e => ({
                    urls: e.urls,
                    size: e.dir ? null : e.size,
                    mtime: e.mtime
                }));
    }
    function run(action, paths = [], message = '', destination = folder, expect = listed(paths)) {
        if (writing || !binding)
            return;
        issue = message;
        phase = action;
        if (action === 'cut' || action === 'remove') {
            const affected = new Set(paths);
            invalidateClipboard = !!clipboard && clipboard.paths.some(path => {
                const parts = path.split('/');
                while (parts.length) {
                    if (affected.has(parts.join('/')))
                        return true;
                    parts.pop();
                }
                return false;
            });
        } else
            invalidateClipboard = false;
        selected = new Set();
        if (action === 'list')
            entries = [];
        else {
            // Mark the saved summary stale even if a batch is interrupted.
            updated(Object.assign({}, binding, {
                pending: true,
                differences: 0
            }));
        }
        ExplorerTools.run(JSON.stringify({
            roots: binding.paths,
            folder: destination,
            action,
            paths,
            expect,
            hash: hashing
        }));
    }
    Connections {
        target: ExplorerTools
        function onFinished(report) {
            const result = JSON.parse(report);
            const action = explorer.phase;
            explorer.phase = '';
            if (result.stale) {
                explorer.clipboard = null;
                staleDialog.open();
                return;
            }
            if (action === 'list') {
                explorer.entries = result.entries ?? [];
                if (result.error)
                    explorer.issue = result.error;
            } else {
                if (explorer.invalidateClipboard && !result.error)
                    explorer.clipboard = null;
                explorer.run('list', [], result.error ?? '');
            }
        }
    }
    Connections {
        target: FileTools
        enabled: explorer.visible
        function onFailed(message) {
            if (message === "File no longer exists")
                staleDialog.open();
            else
                explorer.issue = message;
        }
    }
    onSelectedChanged: {
        if (!selected.size)
            selectionAnchor = "";
    }
    function select(entry, toggle, range) {
        if (range && selectionAnchor) {
            const from = rows.findIndex(e => e.path === selectionAnchor);
            const to = rows.findIndex(e => e.path === entry.path);
            if (from >= 0 && to >= 0) {
                const span = toggle ? new Set(selected) : new Set();
                for (let i = Math.min(from, to); i <= Math.max(from, to); ++i)
                    span.add(rows[i].path);
                selected = span;
                return;
            }
        }
        selectionAnchor = entry.path;
        const next = toggle ? new Set(selected) : new Set();
        if (next.has(entry.path))
            next.delete(entry.path);
        else
            next.add(entry.path);
        selected = next;
    }
    function selectAll() {
        selected = new Set(rows.map(e => e.path));
    }
    function remember(action) {
        if (selected.size)
            clipboard = {
                action,
                paths: Array.from(selected),
                expect: listed(selected)
            };
    }
    function paste() {
        if (clipboard)
            run(clipboard.action, clipboard.paths, '', folder, clipboard.expect ?? []);
    }
    function removeSelection() {
        if (selected.size)
            confirmation.open();
    }
    function upload(urls) {
        if (urls.length)
            run('import', Array.from(urls, url => url.toString()));
    }
    Shortcut {
        sequences: [StandardKey.SelectAll]
        enabled: explorer.shortcuts
        onActivated: explorer.selectAll()
    }
    Shortcut {
        sequences: [StandardKey.Copy]
        enabled: explorer.shortcuts
        onActivated: explorer.remember('copy')
    }
    Shortcut {
        sequences: [StandardKey.Cut]
        enabled: explorer.shortcuts
        onActivated: explorer.remember('cut')
    }
    Shortcut {
        sequences: [StandardKey.Paste]
        enabled: explorer.shortcuts
        onActivated: explorer.paste()
    }
    Shortcut {
        sequences: ['Delete', 'Ctrl+Backspace']
        enabled: explorer.shortcuts
        onActivated: explorer.removeSelection()
    }

    component Tool: Global.ActionToolButton {
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        icon.width: 16
        icon.height: 16
        Global.HoverTip {}
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        enabled: !explorer.writing
        LayoutControls.NavButton {
            text: qsTr('Back to bindings')
            icon.source: '../../assets/icons/layers.svg'
            onClicked: explorer.back()
        }
        LayoutControls.NavButton {
            text: qsTr('Refresh folder')
            icon.source: '../../assets/icons/sync-rounded.svg'
            onClicked: explorer.run('list')
        }
        LayoutControls.FolderBreadcrumb {
            Layout.fillWidth: true
            location: ''
            bindingName: explorer.binding?.name || qsTr('Binding')
            relativePath: explorer.folder
            canGoBack: explorer.cursor > 0
            canGoForward: explorer.cursor + 1 < explorer.history.length
            onBack: explorer.travel(explorer.cursor - 1)
            onForward: explorer.travel(explorer.cursor + 1)
            onNavigateRelative: destination => explorer.visit(destination)
            onReset: explorer.visit('')
        }
    }
    Global.StaleDialog {
        id: staleDialog
        onRescan: explorer.run('list')
    }
    GridLayout {
        Layout.fillWidth: true
        columns: width < 760 ? 1 : 2
        columnSpacing: 8
        rowSpacing: 8
        enabled: !explorer.writing
        Global.ResultControls {
            id: controls
            Layout.fillWidth: true
            Layout.maximumWidth: 420
            hint: qsTr('Search in folder…')
            options: [qsTr('Name (A–Z)'), qsTr('Name (Z–A)'), qsTr('Size (smallest)'), qsTr('Size (largest)'), qsTr('Modified (oldest)'), qsTr('Modified (newest)'), qsTr('XXH3 (ascending)'), qsTr('XXH3 (descending)'), qsTr('Source (first)'), qsTr('Source (last)')]
            onSorted: index => explorer.sort(index)
            onQueryChanged: explorer.selected = new Set()
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            enabled: !explorer.busy
            Item {
                Layout.fillWidth: true
            }
            RowLayout {
                id: selectionBar
                readonly property bool shown: explorer.selected.size > 0 || !!explorer.clipboard
                visible: opacity > 0
                enabled: shown
                opacity: shown ? 1 : 0
                scale: shown ? 1 : 0.92
                spacing: 2
                Behavior on opacity {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }
                Label {
                    visible: explorer.selected.size > 0
                    Layout.rightMargin: 4
                    Layout.preferredHeight: 32
                    verticalAlignment: Text.AlignVCenter
                    text: qsTr('Selected %1').arg(Utils.compactCount(explorer.selected.size))
                    font.pixelSize: Theme.type.labelMedium
                    color: Theme.primaryContainerText
                    leftPadding: 10
                    rightPadding: 10
                    background: Rectangle {
                        radius: Theme.pill(height)
                        color: Theme.primaryContainer
                    }
                }
                Tool {
                    visible: explorer.selected.size > 0
                    text: qsTr('Copy')
                    icon.source: '../../assets/icons/document-duplicate.svg'
                    onClicked: explorer.remember('copy')
                }
                Tool {
                    visible: explorer.selected.size > 0
                    text: qsTr('Cut')
                    icon.source: '../../assets/icons/cut.svg'
                    onClicked: explorer.remember('cut')
                }
                Tool {
                    visible: !!explorer.clipboard
                    text: qsTr('Paste (%1)').arg(Utils.compactCount(explorer.clipboard?.paths.length ?? 0))
                    icon.source: '../../assets/icons/paste.svg'
                    onClicked: explorer.paste()
                }
                Tool {
                    visible: explorer.selected.size > 0
                    text: qsTr('Delete')
                    icon.source: '../../assets/icons/trash.svg'
                    icon.color: Theme.error
                    onClicked: explorer.removeSelection()
                }
            }
            TabBar {
                id: mode
                Layout.preferredWidth: 96
                Layout.preferredHeight: 32
                Material.background: 'transparent'
                Material.elevation: 0
                Global.ModeTab {
                    implicitHeight: 32
                    text: qsTr('Grid')
                    display: AbstractButton.IconOnly
                    icon.source: '../../assets/icons/items-grid-small-16.svg'
                    icon.width: 16
                    icon.height: 16
                    Global.HoverTip {}
                }
                Global.ModeTab {
                    implicitHeight: 32
                    text: qsTr('Table')
                    display: AbstractButton.IconOnly
                    icon.source: '../../assets/icons/rows.svg'
                    icon.width: 16
                    icon.height: 16
                    Global.HoverTip {}
                }
            }
            Global.Button {
                id: create
                text: qsTr('New')
                icon.source: '../../assets/icons/plus.svg'
                icon.width: 16
                icon.height: 16
                Layout.preferredHeight: 32
                topInset: 0
                bottomInset: 0
                verticalPadding: 0
                font.pixelSize: Theme.type.labelLarge
                Material.background: Theme.primaryFill
                Material.foreground: Theme.primaryText
                Material.elevation: 0
                Global.PressFeedback {
                    control: create
                    pressedScale: 0.94
                }
                onClicked: createMenu.popup()
                CreateMenu { id: createMenu }
            }
        }
    }
    RowLayout {
        visible: explorer.issue !== ''
        Label {
            Layout.fillWidth: true
            text: explorer.issue
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideMiddle
            color: Theme.error
            font.pixelSize: Theme.type.bodySmall
        }
        Tool {
            text: qsTr('Dismiss')
            icon.source: '../../assets/icons/x.svg'
            onClicked: explorer.issue = ''
        }
    }
    DropArea {
        id: drop
        Layout.fillHeight: true
        Layout.fillWidth: true
        Layout.minimumHeight: 0
        enabled: !explorer.busy
        onEntered: drag => drag.accepted = drag.hasUrls && !!(drag.supportedActions & Qt.CopyAction)
        onDropped: event => {
            if (event.hasUrls) {
                event.accept(Qt.CopyAction);
                explorer.upload(event.urls);
            }
        }
        ExplorerView {
            id: browser
            anchors.fill: parent
            rows: explorer.rows
            selected: explorer.selected
            cutPaths: new Set(explorer.clipboard?.action === 'cut' ? explorer.clipboard.paths : [])
            sortIndex: controls.sortIndex
            gridMode: mode.currentIndex === 0
            emptyText: explorer.busy || explorer.issue ? '' : controls.query ? qsTr('No matching items') : qsTr('Empty folder · Drop files or folders here')
            onSort: index => explorer.sort(index)
            onSelectEntry: (entry, toggle, range) => explorer.select(entry, toggle, range)
            onSelectBox: paths => {
                explorer.selectionAnchor = paths.values().next().value ?? '';
                explorer.selected = paths;
            }
            onMoveRequested: (paths, target) => {
                explorer.pendingMove = {
                    paths,
                    target
                };
                moveDialog.open();
            }
            onSelectAll: explorer.selectAll()
            onClearSelection: explorer.selected = new Set()
            onOpenEntry: entry => {
                if (entry.dir)
                    explorer.visit(entry.path);
            }
            onBlankContextMenu: {
                explorer.selected = new Set()
                blankMenu.popup()
            }
            onContextMenu: entry => {
                explorer.contextEntry = entry;
                context.popup();
            }
        }
        Global.CardPane {
            anchors.fill: parent
            visible: explorer.busy || drop.containsDrag
            Material.background: drop.containsDrag ? Theme.primaryContainer : Theme.panel
            Material.roundedScale: Material.LargeScale
            Material.elevation: 0
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width
                spacing: drop.containsDrag ? 24 : 8
                Global.FolderIcon {
                    id: dropIcon
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 56
                    Layout.preferredHeight: 56
                    visible: drop.containsDrag
                    color: Theme.primaryFill
                    icon: Qt.resolvedUrl('../../assets/icons/plus.svg')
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
                BusyIndicator {
                    Layout.alignment: Qt.AlignHCenter
                    visible: explorer.busy
                    running: visible
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: drop.containsDrag ? Theme.primaryContainerText : Theme.surfaceText
                    text: drop.containsDrag ? qsTr('Release to copy to all linked locations') : explorer.writing ? qsTr('Updating linked folders…') : explorer.hashing ? qsTr('Hashing files…') : qsTr('Reading folder…')
                    font.pixelSize: drop.containsDrag ? Theme.type.titleMedium : Theme.type.labelLarge
                }
            }
        }
    }
    component CreateMenu: Global.Menu {
        Global.MenuItem {
            text: qsTr('New folder')
            icon.source: '../../assets/icons/folder-plus.svg'
            onTriggered: creation.open()
        }
        Global.MenuItem {
            text: qsTr('Upload files')
            icon.source: '../../assets/icons/arrow-up.svg'
            onTriggered: picker.open()
        }
    }
    CreateMenu {
        id: blankMenu
        Global.MenuItem {
            text: qsTr('Paste')
            enabled: !!explorer.clipboard
            icon.source: '../../assets/icons/paste.svg'
            onTriggered: explorer.paste()
        }
    }
    Global.Menu {
        id: context
        Global.MenuItem {
            visible: !!explorer.contextEntry?.dir
            height: visible ? implicitHeight : 0
            text: qsTr('Open folder')
            icon.source: '../../assets/icons/folder.svg'
            onTriggered: explorer.visit(explorer.contextEntry.path)
        }
        Global.MenuItem {
            text: qsTr('Show in Folder').arg(explorer.contextEntry?.urls.length ?? 0)
            icon.source: '../../assets/icons/folder-search.svg'
            onTriggered: {
                for (const url of explorer.contextEntry.urls)
                    FileTools.reveal(url);
            }
        }
        Global.MenuItem {
            text: qsTr('Copy')
            icon.source: '../../assets/icons/document-duplicate.svg'
            onTriggered: explorer.remember('copy')
        }
        Global.MenuItem {
            text: qsTr('Cut')
            icon.source: '../../assets/icons/cut.svg'
            onTriggered: explorer.remember('cut')
        }
        Global.MenuItem {
            text: qsTr('Paste')
            enabled: !!explorer.clipboard
            icon.source: '../../assets/icons/paste.svg'
            onTriggered: explorer.paste()
        }
        Global.MenuItem {
            text: qsTr('Delete')
            destructive: true
            icon.source: '../../assets/icons/trash.svg'
            onTriggered: explorer.removeSelection()
        }
    }

    Dialogs.FileDialog {
        id: picker
        title: qsTr('Upload files to all linked locations')
        fileMode: Dialogs.FileDialog.OpenFiles
        onAccepted: explorer.upload(selectedFiles)
    }
    Global.Dialog {
        id: creation
        implicitWidth: 400
        title: qsTr('New folder')
        standardButtons: Dialog.Ok | Dialog.Cancel
        onOpened: {
            nameField.clear();
            nameField.forceActiveFocus();
            standardButton(Dialog.Ok).text = qsTr('Create');
            standardButton(Dialog.Ok).enabled = Qt.binding(() => nameField.acceptableInput);
        }
        onAccepted: explorer.run('mkdir', [nameField.text])
        ColumnLayout {
            width: parent.width
            spacing: 12
            Label {
                text: qsTr('Create in all linked locations.')
                font.pixelSize: Theme.type.bodySmall
            }
            Global.CompactField {
                id: nameField
                Layout.fillWidth: true
                hint: qsTr('Folder name')
                validator: RegularExpressionValidator {
                    regularExpression: /^(?!\.{1,2}$)(?=.*\S)[^/\\:]+$/
                }
                onAccepted: creation.accept()
            }
        }
    }
    Global.Dialog {
        id: moveDialog
        readonly property var paths: explorer.pendingMove?.paths ?? []
        readonly property string destination: explorer.pendingMove?.target.name ?? ''
        implicitWidth: 440
        title: qsTr('Move to folder?')
        standardButtons: Dialog.Ok | Dialog.Cancel
        onOpened: standardButton(Dialog.Ok).text = qsTr('Move')
        onAccepted: {
            const move = explorer.pendingMove;
            explorer.run('cut', move.paths, '', move.target.path);
        }
        onClosed: explorer.pendingMove = null
        ColumnLayout {
            width: parent.width
            spacing: 12
            Label {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                text: moveDialog.paths.length === 1 ? qsTr('Move this item into “%1” across all linked locations?').arg(moveDialog.destination) : qsTr('Move %1 items into “%2” across all linked locations?').arg(moveDialog.paths.length).arg(moveDialog.destination)
                font.pixelSize: Theme.type.bodySmall
            }
            Label {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                maximumLineCount: 5
                text: moveDialog.paths.slice(0, 5).map(path => path.split('/').pop()).join('\n')
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.type.labelMedium
            }
        }
    }
    Global.Dialog {
        id: confirmation
        implicitWidth: 440
        title: qsTr('Delete selected items?')
        standardButtons: Dialog.Ok | Dialog.Cancel
        onOpened: {
            standardButton(Dialog.Ok).text = qsTr('Delete');
            standardButton(Dialog.Ok).Material.foreground = Theme.error;
        }
        onAccepted: explorer.run('remove', Array.from(explorer.selected))
        ColumnLayout {
            width: parent.width
            spacing: 12
            Label {
                Layout.fillWidth: true
                text: qsTr('Permanently delete %1 items and their contents from all linked locations? This cannot be undone.').arg(explorer.selected.size)
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.type.bodySmall
            }
            Label {
                Layout.fillWidth: true
                text: Array.from(explorer.selected).slice(0, 5).join('\n') + (explorer.selected.size > 5 ? '\n…' : '')
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.type.labelMedium
            }
        }
    }
}
