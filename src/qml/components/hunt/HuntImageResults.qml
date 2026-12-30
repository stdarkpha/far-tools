pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

HuntReview {
    id: gallery
    property string query: saved?.query ?? ""
    property int order: saved?.sort ?? 0
    view: () => ({
                query,
                sort: order
            })
    readonly property var filtered: filterGroups(query, order)
    readonly property bool pending: settings.preset !== options.preset || settings.threshold !== options.threshold || settings.aspect !== options.aspect

    component Action: Global.Button {
        id: action
        Layout.preferredHeight: 28
        topInset: 0
        bottomInset: 0
        verticalPadding: 0
        horizontalPadding: 8
        font.pixelSize: Theme.type.labelMedium
        icon.width: 16
        icon.height: 16
        flat: true
        Global.PressFeedback {
            control: action
            pressedScale: 0.94
        }
    }
    component Tool: Global.ActionToolButton {
        id: tool
        Layout.preferredWidth: 28
        Layout.preferredHeight: 28
        padding: 0
        icon.width: 16
        icon.height: 16
        background: Global.RoundedState {
            control: tool
            radius: Theme.pill(height)
        }
        Global.HoverTip {}
    }
    // Chevron fills under half its viewBox; 24 matches other icons at 16.
    component Chevron: Tool {
        icon.source: "../../assets/icons/chevron-down.svg"
        icon.width: 24
        icon.height: 24
    }
    component Panel: Global.CardPane {
        horizontalPadding: 16
        verticalPadding: 8
        Material.background: Theme.panel
        Material.roundedScale: Material.LargeScale
        Material.elevation: 0
    }
    component Badge: Label {
        id: badge
        font.pixelSize: Theme.type.labelMedium
        color: Theme.primary
        leftPadding: 10
        rightPadding: 10
        topPadding: 4
        bottomPadding: 4
        background: Rectangle {
            radius: Theme.pill(height)
            color: Qt.alpha(badge.color, 0.12)
        }
    }
    component Title: Label {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        color: Theme.cardTitle
        font.pixelSize: Theme.type.labelLarge
        font.weight: Font.Medium
        elide: Text.ElideRight
    }
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 44 * opacity
        visible: opacity > 0
        enabled: gallery.selected.size > 0
        clip: true
        opacity: enabled ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 400
                easing.type: Easing.OutCubic
            }
        }
        Panel {
            width: parent.width
            Material.background: Qt.tint(Theme.panel, Qt.alpha(Theme.primary, 0.08))
            contentItem: RowLayout {
                spacing: 4
                Title {
                    text: qsTr("%1 selected").arg(gallery.selected.size)
                    color: Theme.primary
                }
                Action {
                    text: qsTr("Quarantine")
                    icon.source: "../../assets/icons/archive.svg"
                    Material.foreground: Theme.tertiary
                    onClicked: gallery.process("quarantine", Array.from(gallery.selected))
                }
                Action {
                    text: qsTr("Delete")
                    icon.source: "../../assets/icons/trash.svg"
                    Material.foreground: Theme.error
                    onClicked: gallery.process("delete", Array.from(gallery.selected))
                }
                Action {
                    text: qsTr("Clear")
                    onClicked: gallery.selected = new Set()
                }
            }
        }
    }
    ListView {
        id: groups
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        clip: true
        spacing: 8
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: Global.ScrollThumb {}
        model: gallery.filtered
        header: ColumnLayout {
            width: groups.width
            // ListView otherwise anchors the first group when the settings grow.
            property real previousHeight: 0
            onHeightChanged: {
                if (!groups.moving && (groups.atYBeginning || Math.abs(groups.contentY + previousHeight) < 1))
                    Qt.callLater(groups.positionViewAtBeginning);
                previousHeight = height;
            }
            spacing: 8
            Global.FolderPanel {
                Layout.fillWidth: true
                folders: gallery.report.folders
                editablePaths: true
                heading: qsTr("Photo similarity scan")
                modeText: qsTr("Visual Hunt")
                modeHint: qsTr("Scan options")
                onConfigure: gallery.configure()
                onRescan: gallery.rescan()
                onAddFolder: gallery.add()
                onClearFolders: gallery.clear()
                onRemoveFolder: index => gallery.remove(index)
                onReplaceFolder: index => gallery.replaceFolder(index)
                onOpenFailed: message => gallery.openFailed(message)
                statistics: ColumnLayout {
                    spacing: 12
                    HuntStats {
                        Layout.fillWidth: true
                        review: gallery
                    }
                    HuntDetection {
                        id: detection
                        Layout.fillWidth: true
                        inlineMode: true
                        Component.onCompleted: {
                            load(gallery.saved?.settings ?? gallery.options);
                            gallery.settings = Qt.binding(() => Object.assign({}, gallery.options, detection.config));
                        }
                    }
                    Label {
                        visible: gallery.pending
                        text: qsTr("Rescan all to apply these settings.")
                        color: Theme.tertiary
                        font.pixelSize: Theme.type.labelMedium
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 8
                visible: gallery.report.groups.length > 0
                spacing: 4
                Global.ResultControls {
                    Layout.fillWidth: true
                    Layout.maximumWidth: 420
                    controlHeight: 28
                    options: [qsTr("Extra size"), qsTr("Most copies"), qsTr("Name (A–Z)")]
                    Component.onCompleted: {
                        sortIndex = gallery.order;
                        query = gallery.query;
                    }
                    onQueryChanged: gallery.query = query
                    onSorted: index => {
                        sortIndex = index;
                        gallery.order = index;
                    }
                }
                Item {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 0
                }
                Chevron {
                    text: gallery.expandAll ? qsTr("Collapse all") : qsTr("Expand all")
                    rotation: gallery.expandAll ? 180 : 0
                    onClicked: {
                        gallery.expanded = new Set();
                        gallery.expandAll = !gallery.expandAll;
                    }
                }
                Tool {
                    text: qsTr("Select extra copies in filtered groups")
                    icon.source: "../../assets/icons/square-check.svg"
                    enabled: gallery.filtered.length > 0
                    onClicked: bulk.popup()
                    Global.Menu {
                        id: bulk
                        Repeater {
                            model: gallery.keepOptions
                            Global.MenuItem {
                                required property int index
                                required property string modelData
                                text: modelData
                                onTriggered: gallery.keep(gallery.filtered, index)
                            }
                        }
                    }
                }
            }
            Panel {
                Layout.fillWidth: true
                visible: !gallery.filtered.length
                verticalPadding: 32
                contentItem: Label {
                    horizontalAlignment: Text.AlignHCenter
                    text: gallery.report.groups.length ? qsTr("No matching groups") : qsTr("No visual duplicates found")
                    font.pixelSize: Theme.type.titleMedium
                }
            }
        }
        delegate: Panel {
            id: group
            required property var modelData
            readonly property var files: modelData.files
            readonly property string key: files[0].url
            readonly property bool opened: gallery.expandAll !== gallery.expanded.has(key)
            readonly property int distance: files.reduce((n, f) => Math.max(n, f.distance), 0)
            readonly property int selectedCount: files.filter(f => gallery.selected.has(f.url)).length
            width: groups.width
            horizontalPadding: 12
            contentItem: ColumnLayout {
                spacing: 0
                RowLayout {
                    spacing: 4
                    Chevron {
                        text: group.opened ? qsTr("Collapse group") : qsTr("Expand group")
                        rotation: group.opened ? 180 : 0
                        Behavior on rotation {
                            NumberAnimation {
                                duration: 400
                                easing.type: Easing.OutCubic
                            }
                        }
                        onClicked: gallery.toggleGroup(group.key)
                    }
                    Title {
                        text: groups.width < 620 ? qsTr("%1 photos").arg(group.files.length) : qsTr("%1 visually similar images").arg(group.files.length)
                    }
                    Badge {
                        text: gallery.options.quick ? qsTr("Exact") : qsTr("Δ%1 Hamming").arg(group.distance)
                        color: group.distance <= 5 ? Theme.primary : group.distance <= 10 ? Theme.tertiary : Theme.error
                        Global.HoverTip {
                            visible: distanceHover.hovered
                            text: qsTr("Largest hash distance from the first image")
                        }
                        HoverHandler {
                            id: distanceHover
                        }
                    }
                    Action {
                        text: qsTr("Keep best quality")
                        Material.foreground: Theme.primary
                        Global.HoverTip {
                            text: qsTr("Keep the largest file and select the other copies")
                        }
                        onClicked: gallery.keep([group.modelData], 2)
                    }
                    Action {
                        text: qsTr("Keep newest")
                        onClicked: gallery.keep([group.modelData], 0)
                    }
                }
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: (tiles.implicitHeight + 8) * opacity
                    clip: true
                    enabled: group.opened
                    opacity: group.opened ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 400
                            easing.type: Easing.InOutCubic
                        }
                    }
                    Loader {
                        id: tiles
                        y: 8
                        width: parent.width
                        active: group.opened || parent.opacity > 0
                        sourceComponent: HuntPhotos {
                            groupData: group.modelData
                            selection: gallery.selected
                            lastCopy: group.selectedCount === group.files.length - 1
                            onToggle: file => gallery.toggle(file)
                        }
                    }
                }
            }
        }
    }
}
