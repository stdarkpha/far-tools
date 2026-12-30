pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import QtQuick.Layouts

import "../../composables"
import "../global"
import "../global" as Global

Pane {
    id: builder
    property string symbol: "file"
    property string tint
    readonly property color selected: tint || Theme.primary
    readonly property var symbols: [
        "file", "music", "image", "video", "file-archive", "file-text", "file-code", "file-spreadsheet",
        "film", "folder", "archive", "code", "database", "box", "sparkles", "layers",
        "camera", "headphones", "package", "terminal", "cpu", "hard-drive", "palette", "gamepad-2",
        "book-open", "mail", "lock"
    ]
    function reset(icon, colorValue) {
        symbol = icon
        tint = colorValue
        hex.text = selected.toString().toUpperCase()
        search.clear()
        toggle.checked = true
    }
    onSelectedChanged: hex.text = selected.toString().toUpperCase()
    padding: 12
    Material.background: Theme.dialogInset
    Material.foreground: Theme.surfaceVariantText
    Material.roundedScale: Theme.radius(Material.ExtraLargeScale)
    Material.elevation: 0

    ColumnLayout {
        width: builder.availableWidth
        spacing: 8
        Global.Button {
            id: toggle
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            flat: true
            checkable: true
            checked: true
            horizontalPadding: 8
            verticalPadding: 0
            topInset: 0; bottomInset: 0
            text: qsTr("Icon Builder")
            contentItem: RowLayout {
                spacing: 12
                Impl.ColorImage {
                    source: "../../assets/icons/palette.svg"
                    sourceSize: Qt.size(24, 24)
                    color: Theme.primary
                }
                Label {
                    Layout.fillWidth: true
                    text: toggle.text
                    font.pixelSize: Theme.type.titleMedium
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }
                Impl.ColorImage {
                    source: "../../assets/icons/chevron-down.svg"
                    sourceSize: Qt.size(24, 24)
                    rotation: 180 * details.reveal
                    color: Theme.surfaceVariantText
                }
            }
        }
        Item {
            id: details
            property real reveal: toggle.checked ? 1 : 0
            Behavior on reveal { NumberAnimation { duration: 400; easing.type: Easing.InOutCubic } }
            Layout.fillWidth: true
            implicitHeight: fields.implicitHeight * reveal
            opacity: reveal
            clip: true
            visible: reveal > 0
            ColumnLayout {
                id: fields
                width: parent.width
                spacing: 16
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 16
                    FolderIcon {
                        id: folder
                        Layout.preferredWidth: 48
                        Layout.preferredHeight: 48
                        color: builder.selected
                        iconColor: Theme.presetGlyph(color)
                        icon: "../../assets/icons/" + builder.symbol + ".svg"
                    }
                    FileIcon {
                        Layout.preferredWidth: 48
                        Layout.preferredHeight: 48
                        color: builder.selected
                        icon: folder.icon
                        iconColor: folder.iconColor
                    }
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("Folder and file preview")
                    font.pixelSize: Theme.type.bodySmall
                    color: Theme.surfaceVariantText
                }
                Label { text: qsTr("Color Palette"); font.pixelSize: Theme.type.labelMedium }
                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    Row {
                        spacing: 8
                        // Show custom hues even when they don't match a swatch.
                        Rectangle { width: 36; height: 36; radius: Theme.radius(12); color: builder.selected }
                        CompactField {
                            id: hex
                            width: 108
                            hint: qsTr("Hex color")
                            maximumLength: 7
                            onTextEdited: {
                                if (/^#?[0-9a-fA-F]{6}$/.test(text))
                                    builder.tint = "#" + text.slice(-6)
                            }
                            onEditingFinished: text = builder.selected.toString().toUpperCase()
                        }
                    }
                    Row {
                        Repeater {
                            model: Theme.presetColors
                            delegate: ActionToolButton {
                                id: swatch
                                required property color modelData
                                width: 28
                                height: 40
                                text: modelData.toString()
                                icon.source: modelData === builder.selected ? "../../assets/icons/check.svg" : ""
                                icon.color: Theme.presetGlyph(modelData)
                                icon.width: 16
                                icon.height: 16
                                padding: 0
                                Material.background: modelData
                                // Material tool buttons don't paint a solid swatch.
                                background: Rectangle {
                                    anchors.centerIn: parent
                                    width: 24; height: 24; radius: 12
                                    color: swatch.modelData
                                    border.width: swatch.hovered || swatch.visualFocus ? 2 : 0
                                    border.color: Theme.surfaceText
                                }
                                onClicked: builder.tint = modelData === Theme.primary ? "" : text
                            }
                        }
                    }
                }
                RowLayout {
                    Label { text: qsTr("Hue"); font.pixelSize: Theme.type.bodySmall }
                    Slider {
                        id: hue
                        Material.accent: Theme.folderPaper
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        value: Math.max(0, builder.selected.hsvHue)
                        Accessible.name: qsTr("Hue")
                        onMoved: builder.tint = Theme.hueColor(value).toString()
                        // The stock slider track has no spectrum option.
                        background: Rectangle {
                            x: hue.leftPadding
                            y: (hue.height - height) / 2
                            width: hue.availableWidth
                            height: 8; radius: 4
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: Theme.hueColor(0) }
                                GradientStop { position: 1/6; color: Theme.hueColor(1/6) }
                                GradientStop { position: 2/6; color: Theme.hueColor(2/6) }
                                GradientStop { position: 0.5; color: Theme.hueColor(0.5) }
                                GradientStop { position: 4/6; color: Theme.hueColor(4/6) }
                                GradientStop { position: 5/6; color: Theme.hueColor(5/6) }
                                GradientStop { position: 1; color: Theme.hueColor(1) }
                            }
                        }
                    }
                }
                Label {
                    text: qsTr("Select Icon")
                    font.pixelSize: Theme.type.labelMedium
                    color: search.activeFocus ? Theme.primary : Theme.surfaceVariantText
                }
                CompactField {
                    id: search
                    Layout.fillWidth: true
                    hint: qsTr("Search icons…")
                    searchField: true
                    readonly property string query: text.trim().toLowerCase()
                }
                Grid {
                    id: iconGrid
                    Layout.fillWidth: true
                    columns: 8
                    rowSpacing: 4
                    columnSpacing: 4
                    Repeater {
                        id: results
                        model: builder.symbols.filter(s => s.includes(search.query))
                        delegate: ActionToolButton {
                            id: iconChoice
                            required property string modelData
                            background: RoundedState {
                                control: iconChoice
                                anchors.centerIn: parent
                                width: iconChoice.height
                                height: iconChoice.height
                                radius: Theme.pill(height)
                                highlighted: iconChoice.checked
                            }
                            width: Math.floor((iconGrid.width + 4) / 8) - 4
                            height: 32
                            padding: 0
                            text: modelData
                            icon.source: "../../assets/icons/" + modelData + ".svg"
                            icon.width: 24
                            icon.height: 24
                            icon.color: checked ? Theme.primary : Theme.surfaceVariantText
                            checked: builder.symbol === modelData
                            HoverTip {}
                            onClicked: builder.symbol = modelData
                        }
                    }
                }
                Label {
                    visible: !results.count
                    text: qsTr("No matching icons")
                    color: Theme.surfaceVariantText
                    font.pixelSize: Theme.type.bodySmall
                }
            }
        }
    }
}
