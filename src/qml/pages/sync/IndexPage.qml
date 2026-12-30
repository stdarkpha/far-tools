pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import QtQuick.Layouts
import QtCore
import "../../composables"
import "../../components/global" as Global
import "../../components/sync"

Pane {
    id: page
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
    property var removing: null
    property var bindings: []
    readonly property var matches: {
        const term = search.text.trim().toLowerCase();
        const items = bindings.filter(item => (!type.currentIndex || item.type === ["", "Folder", "Volume", "Mix"][type.currentIndex]) && (filter.currentIndex !== 1 || (!item.differences && !item.pending)) && (filter.currentIndex !== 2 || item.differences) && (item.name.toLowerCase().includes(term) || item.paths.some(path => Neat.displayPath(path).toLowerCase().includes(term))));
        if (filter.currentIndex === 3)
            items.sort((a, b) => a.name.localeCompare(b.name));
        if (filter.currentIndex === 4)
            items.sort((a, b) => b.bytes - a.bytes);
        return items;
    }
    Settings {
        id: settings
        location: StandardPaths.writableLocation(StandardPaths.AppConfigLocation) + "/bindings.ini"
        property string records: "[]"
    }
    Component.onCompleted: bindings = JSON.parse(settings.records)
    function save(items) {
        bindings = items;
        settings.records = JSON.stringify(items);
        settings.sync();
    }
    function openSelection(intent) {
        const explorer = intent.action === "explorer" || intent.action === 1;
        if (!explorer && intent.action !== "compare" && intent.action !== 0)
            return;
        if (intent.kind !== "folders" || !intent.urls || intent.urls.length < 2)
            return;
        openedBinding = null;
        reviewId = null;
        const draft = editor.wheelDraft(intent.urls);
        if (!draft)
            return;

        // Only reuse wheel-owned records. Folder order determines comparison sources.
        let item = bindings.find(b => b.wheel === true && b.name !== "bind" && b.id !== "bind" && JSON.stringify(b.paths) === JSON.stringify(draft.paths));
        if (!item) {
            if (draft.name === "bind")
                draft.name = qsTr("bind (wheel)");
            while (bindings.some(b => b.id === draft.id))
                draft.id++;
            item = Object.assign(draft, { wheel: true, pending: true, files: 0, bytes: 0, differences: 0 });
            save([item].concat(bindings));
        }
        clearFilters();
        if (explorer)
            openedBinding = item;
        else
            reviewId = item.id;
        cache.saveSoon();
    }
    function clearFilters() {
        search.clear();
        type.currentIndex = 0;
        filter.currentIndex = 0;
    }
    component FilterBox: Global.ComboBox {
        required property url symbol
        compact: true
        leftPadding: 32
        Layout.preferredWidth: 140
        Layout.fillWidth: true
        Layout.maximumWidth: 140
        popup.width: 200
        Impl.ColorImage {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            source: parent.symbol
            sourceSize: Qt.size(16, 16)
            color: Theme.surfaceVariantText
        }
    }
    component CreateButton: Global.Button {
        id: create
        text: qsTr("New Binding")
        icon.source: "../../assets/icons/link.svg"
        icon.width: 16
        icon.height: 16
        icon.color: Theme.primaryText
        spacing: 4
        leftPadding: 12
        rightPadding: 16
        font.pixelSize: Theme.type.labelMedium
        Layout.preferredHeight: 32
        verticalPadding: 0
        topInset: 0
        bottomInset: 0
        Material.background: Theme.primaryFill
        Material.foreground: Theme.primaryText
        Material.elevation: 0
        Global.PressFeedback {
            control: create
            pressedScale: 0.94
        }
        onClicked: editor.show(null, true)
    }
    Component.onDestruction: cache.save()
    // Leaving must not cut off file changes in progress.
    readonly property bool writing: !!(browser.item as ExplorerPage)?.writing || !!(comparison.item as ComparePage)?.writing
    property var savedChild: null
    Global.PageState {
        id: cache
        key: "sync"
        locked: page.writing || editor.visible || !!page.removing
        open: intent => page.openSelection(intent)
        capture: () => ({
                    query: search.text,
                    type: type.currentIndex,
                    filter: filter.currentIndex,
                    opened: page.openedBinding?.id ?? null,
                    review: page.reviewId,
                    child: (browser.item as ExplorerPage)?.capture() ?? (comparison.item as ComparePage)?.capture() ?? null
                })
        apply: saved => {
            if (!saved)
                return;
            search.text = saved.query;
            type.currentIndex = saved.type;
            filter.currentIndex = saved.filter;
            if (Navigation.intent?.feature === "sync")
                return;
            page.savedChild = saved.child;
            page.openedBinding = page.bindings.find(b => b.id === saved.opened) ?? null;
            page.reviewId = page.bindings.find(b => b.id === saved.review)?.id ?? null;
            page.savedChild = null;
        }
    }
    property var openedBinding: null
    Loader {
        id: browser
        anchors.fill: parent
        active: page.openedBinding !== null
        sourceComponent: ExplorerPage {
            binding: page.openedBinding
            saved: page.savedChild
            onBack: page.openedBinding = null
            onUpdated: item => page.save(page.bindings.map(b => b.id === item.id ? item : b))
        }
    }
    property var reviewId: null
    Loader {
        id: comparison
        anchors.fill: parent
        active: page.reviewId !== null
        sourceComponent: ComparePage {
            bindings: page.bindings
            initialId: page.reviewId
            saved: page.savedChild
            onBack: page.reviewId = null
            onEditFolders: item => editor.show(item, true)
            onUpdated: item => {
                page.save(page.bindings.map(b => b.id === item.id ? item : b));
                cache.saveSoon();
            }
        }
    }
    ColumnLayout {
        anchors.fill: parent
        visible: !comparison.active && !browser.active
        spacing: 12
        GridLayout {
            Layout.fillWidth: true
            columns: page.availableWidth < 760 ? 1 : 2
            rowSpacing: 8
            columnSpacing: 20
            Item {
                Layout.fillWidth: true
                implicitHeight: search.implicitHeight
                Global.CompactField {
                    id: search
                    width: Math.min(parent.width, 240)
                    compact: true
                    searchField: true
                    hint: qsTr("Search bindings…")
                    rightPadding: length ? 32 : 16
                    Global.ActionToolButton {
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        width: 24
                        height: 24
                        icon.width: 16
                        icon.height: 16
                        visible: search.length > 0
                        text: qsTr("Clear search")
                        icon.source: "../../assets/icons/x.svg"
                        onClicked: search.clear()
                    }
                }
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                Layout.minimumWidth: Math.min(page.availableWidth, implicitWidth)
                spacing: 12
                FilterBox {
                    id: type
                    symbol: "../../assets/icons/layers.svg"
                    Accessible.name: qsTr("Binding type")
                    model: [qsTr("Types"), qsTr("Folder"), qsTr("Volume"), qsTr("Mix")]
                }
                FilterBox {
                    id: filter
                    symbol: "../../assets/icons/filter.svg"
                    Accessible.name: qsTr("Filter or sort bindings")
                    model: [qsTr("Filter"), qsTr("Ready"), qsTr("Conflict"), qsTr("Name A–Z"), qsTr("Largest")]
                }
                CreateButton {}
            }
        }
        Global.CardPane {
            id: panel
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            padding: 16
            clip: false
            Material.background: Theme.panel
            Material.roundedScale: Material.LargeScale
            Material.elevation: 0
            // Expand only the clipping boundary, not the grid or its cells.
            Item {
                id: viewport
                readonly property int glowMargin: 24
                anchors.fill: parent
                anchors.margins: -glowMargin
                clip: true
                GridView {
                    id: grid
                    anchors.fill: parent
                    anchors.margins: viewport.glowMargin
                    clip: false
                    boundsBehavior: Flickable.StopAtBounds
                    readonly property int columns: Math.max(1, Math.floor((width + 12) / 268))
                    cellWidth: width / columns
                    cellHeight: 268
                    model: page.matches
                    ScrollBar.vertical: Global.ScrollThumb {}
                    populate: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: 400
                            easing.type: Easing.OutCubic
                        }
                    }
                    delegate: BindingCard {
                        id: card
                        required property var modelData
                        width: grid.cellWidth - 12
                        height: grid.cellHeight - 16
                        record: modelData
                        onInspect: {
                            if (record.differences)
                                page.reviewId = record.id;
                            else
                                page.openedBinding = record;
                        }
                        onEdit: editor.show(record, true)
                        onRescan: page.reviewId = record.id
                        onRemove: page.removing = record
                    }
                }
            }
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width
                visible: !page.matches.length
                spacing: 8
                Global.Button {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 56
                    Layout.preferredHeight: 56
                    visible: panel.height >= 256
                    topInset: 0
                    bottomInset: 0
                    leftPadding: 0
                    rightPadding: 0
                    verticalPadding: 0
                    flat: true
                    Material.elevation: 0
                    text: emptyAction.text
                    contentItem: Global.FolderIcon {
                        externalHover: emptyAction.hovered
                        color: Theme.primaryFill
                        icon: Qt.resolvedUrl(page.bindings.length ? "../../assets/icons/search.svg" : "../../assets/icons/link.svg")
                    }
                    onClicked: emptyAction.click()
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 16
                    text: page.bindings.length ? qsTr("No matching bindings") : qsTr("Link your first folders")
                    font.pixelSize: Theme.type.titleMedium
                    color: Theme.surfaceText
                }
                Label {
                    Layout.fillWidth: true
                    font.pixelSize: Theme.type.bodySmall
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: page.bindings.length ? qsTr("Try another name or clear the filters.") : qsTr("Compare and Sync files across drive and folders.")
                    color: Theme.surfaceVariantText
                }
                Global.Button {
                    id: emptyAction
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 8
                    hoverEnabled: true
                    text: page.bindings.length ? qsTr("Clear filters") : qsTr("New Binding")
                    icon.source: page.bindings.length ? "../../assets/icons/x.svg" : "../../assets/icons/link.svg"
                    icon.color: Theme.primaryText
                    Material.background: Theme.primaryFill
                    Material.foreground: Theme.primaryText
                    Material.elevation: 0
                    Global.PressFeedback {
                        control: emptyAction
                        pressedScale: 0.94
                    }
                    onClicked: page.bindings.length ? page.clearFilters() : editor.show(null, true)
                }
            }
        }
    }
    BindingDialog {
        id: editor
        onReview: item => page.reviewId = item.id
        onSaved: item => {
            const review = comparison.item as ComparePage;
            if (review) {
                review.binding = item;
                review.updated(item);
                review.scan(false);
                return;
            }
            page.clearFilters();
            page.save([item].concat(page.bindings.filter(b => b.id !== item.id)));
            grid.positionViewAtBeginning();
        }
    }
    Global.Dialog {
        visible: !!page.removing
        title: qsTr("Remove binding?")
        width: 400
        standardButtons: Dialog.Cancel | Dialog.Ok
        contentItem: Label {
            text: qsTr("Unlink %1? The folders and their files will stay on disk.").arg(page.removing?.name ?? "")
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
        }
        onAccepted: page.save(page.bindings.filter(item => item.id !== page.removing.id))
        onClosed: page.removing = null
    }
}
