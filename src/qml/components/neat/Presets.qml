pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

ColumnLayout {
    id: presets
    property ScannedFiles preview: null
    readonly property bool selecting: preview !== null
    spacing: 8
    Layout.alignment: Qt.AlignCenter

    RowLayout {
        visible: !presets.selecting
        Label {
            Layout.fillWidth: true
            text: qsTr("Category Presets")
            color: Theme.primary
            font.pixelSize: Theme.type.titleMedium
            font.weight: Font.Medium
        }
        Global.Button {
            id: addPresetButton
            Layout.preferredHeight: 32
            topInset: 0
            bottomInset: 0
            verticalPadding: 0
            leftPadding: 12
            rightPadding: 16
            spacing: 4
            font.pixelSize: Theme.type.labelMedium
            icon.width: 16
            icon.height: 16
            text: qsTr("Add Preset")
            icon.source: "../../assets/icons/plus.svg"
            icon.color: Theme.primaryText
            Material.background: Theme.primaryFill
            Material.foreground: Theme.primaryText
            Material.elevation: 0
            scale: 1
            onPressed: bounceAddPreset.stop()
            onClicked: {
                bounceAddPreset.restart()
                editor.edit(-1)
            }
            SequentialAnimation {
                id: bounceAddPreset
                NumberAnimation { target: addPresetButton; property: "scale"; from: 0.9; to: 1.08; duration: 120; easing.type: Easing.OutQuad }
                NumberAnimation { target: addPresetButton; property: "scale"; to: 1.0; duration: 280; easing.type: Easing.OutElastic; easing.amplitude: 0.8; easing.period: 0.45 }
            }
        }
    }

    ListView {
        id: cards
        Layout.fillWidth: true
        Layout.preferredHeight: count ? (presets.selecting ? 56 : 72) : 0
        orientation: ListView.Horizontal
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        spacing: 12
        model: Neat.presets
        ScrollBar.horizontal: Global.ScrollThumb {}
        readonly property int columns: Math.max(1, Math.min(4, Math.floor((width + spacing) / 204)))

        delegate: Pane {
            id: card
            hoverEnabled: true
            required property int index
            required property string symbol
            required property string tint
            required property string name
            required property string extensions
            readonly property var category: presets.selecting ? presets.preview.categories[index] : null
            readonly property int total: category ? category.entries.length : 0
            readonly property int selectedCount: category ? presets.preview.count(category.entries) : 0
            width: (cards.width + cards.spacing) / cards.columns - cards.spacing
            height: implicitHeight
            horizontalPadding: 16
            verticalPadding: 8
            rightPadding: presets.selecting ? 16 : 4
            Material.background: selectedCount ? Theme.primaryContainer : Theme.surfaceContainerHigh
            Material.roundedScale: Theme.radius(Material.LargeScale)
            Material.elevation: 0

            RowLayout {
                anchors.fill: parent
                spacing: 8
                Global.Button {
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    horizontalPadding: 0
                    leftPadding: 0
                    rightPadding: 0
                    verticalPadding: 0
                    topInset: 0
                    bottomInset: 0
                    enabled: !presets.selecting
                    Accessible.ignored: presets.selecting
                    text: qsTr("Edit %1").arg(card.name)
                    flat: true
                    hoverEnabled: true
                    contentItem: Global.FolderIcon {
                        externalHover: card.hovered
                        color: card.category ? card.category.preset.tint : card.tint || Theme.primaryFill
                        iconColor: Theme.presetGlyph(color)
                        icon: "../../assets/icons/" + card.symbol + ".svg"
                        scale: .85
                    }
                    Material.elevation: 0
                    Global.HoverTip {}
                    onClicked: editor.edit(card.index)
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Label {
                        Layout.fillWidth: true
                        text: card.name
                        color: card.selectedCount ? Theme.primaryContainerText : Theme.surfaceText
                        font.pixelSize: Theme.type.labelLarge
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                    Label {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        text: presets.selecting ? card.extensions : qsTr("%1 extensions").arg(card.extensions.split(",").length)
                        font.pixelSize: Theme.type.bodySmall
                        color: card.selectedCount ? Theme.primaryContainerText : Theme.surfaceVariantText
                        elide: Text.ElideRight
                    }
                }
                Label {
                    visible: presets.selecting
                    text: String(card.selectedCount).padStart(2, "0") + "/" + String(card.total).padStart(2, "0")
                    font.pixelSize: Theme.type.labelMedium
                    color: card.selectedCount ? Theme.primaryContainerText : Theme.surfaceVariantText
                }
                Global.ActionToolButton {
                    visible: !presets.selecting
                    Layout.preferredWidth: 36
                    text: qsTr("Manage %1").arg(card.name)
                    Global.HoverTip { text: card.extensions }
                    icon.source: "../../assets/icons/ellipsis-vertical.svg"
                    onClicked: menu.popup()
                    Global.Menu {
                        id: menu
                        Global.MenuItem {
                            text: qsTr("Edit preset")
                            icon.source: "../../assets/icons/pencil.svg"
                            onTriggered: editor.edit(card.index)
                        }
                        MenuSeparator { horizontalPadding: 8 }
                        Global.MenuItem {
                            text: qsTr("Remove preset")
                            icon.source: "../../assets/icons/trash.svg"
                            destructive: true
                            onTriggered: Neat.presets.remove(card.index)
                        }
                    }
                }
            }
            Global.Button {
                parent: card
                anchors.fill: parent
                visible: presets.selecting
                enabled: card.total > 0
                Accessible.name: card.name
                flat: true
                topInset: 0
                bottomInset: 0
                Material.roundedScale: card.Material.roundedScale
                onClicked: presets.preview.toggle(card.category.entries)
            }
        }
    }

    PresetDialog {
        id: editor
        onPresetAdded: cards.positionViewAtEnd()
    }
}
