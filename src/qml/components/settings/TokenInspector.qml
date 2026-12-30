pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../../utils/Palettes.js" as Palettes
import "../global" as Global

ColumnLayout {
    id: inspector
    required property var tokens
    property bool editable: false
    signal edit(string name, string hex)
    readonly property bool grouped: view.currentIndex === 0
    readonly property var sections: Palettes.sections(tokens, search.text, grouped)
    spacing: 16
    onGroupedChanged: fade.restart()
    onTokensChanged: if (!editable)
        fade.restart()

    NumberAnimation {
        id: fade
        target: results
        property: "opacity"
        from: 0
        to: 1
        duration: 400
        easing.type: Easing.OutCubic
    }

    Flow {
        Layout.fillWidth: true
        spacing: 8
        Global.CompactField {
            id: search
            width: 200
            compact: true
            searchField: true
            hint: qsTr("Search token or hex")
        }
        TabBar {
            id: view
            width: 160
            height: 32
            Material.background: "transparent"
            Material.elevation: 0
            Global.ModeTab {
                text: qsTr("Grouped")
            }
            Global.ModeTab {
                text: qsTr("Flat")
            }
        }
        ActionButton {
            height: 32
            text: qsTr("Resync")
            icon.source: "../../assets/icons/sync-rounded.svg"
            visible: !inspector.editable
        }
        ActionButton {
            height: 32
            text: qsTr("Pick color file")
            icon.source: "../../assets/icons/file-code.svg"
            visible: !inspector.editable
        }
    }
    Label {
        Layout.fillWidth: true
        Layout.topMargin: 24
        Layout.bottomMargin: 24
        visible: !inspector.sections.length
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("No matching tokens")
        color: Theme.surfaceVariantText
    }
    ColumnLayout {
        id: results
        Layout.fillWidth: true
        spacing: 20
        Repeater {
            model: inspector.sections
            ColumnLayout {
                id: section
                required property var modelData
                Layout.fillWidth: true
                spacing: 8
                RowLayout {
                    visible: section.modelData.title !== ""
                    spacing: 8
                    Label {
                        text: section.modelData.title
                        font.pixelSize: Theme.type.labelLarge
                        font.weight: Font.DemiBold
                    }
                    Badge {
                        text: section.modelData.items.length
                    }
                }
                Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: section.modelData.description
                    wrapMode: Text.WordWrap
                    font.pixelSize: Theme.type.bodySmall
                    color: Theme.surfaceVariantText
                }
                // Flow keeps tile width constant when a row is not full.
                Flow {
                    id: tiles
                    readonly property int columns: Math.max(2, Math.floor((width + spacing) / 156))
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: section.modelData.items
                        TokenTile {
                            required property var modelData
                            token: modelData
                            editable: inspector.editable
                            onClicked: inspector.edit(modelData.name, modelData.hex)
                            width: Math.floor((tiles.width - tiles.spacing * (tiles.columns - 1)) / tiles.columns)
                            height: 140
                        }
                    }
                }
            }
        }
    }
}
