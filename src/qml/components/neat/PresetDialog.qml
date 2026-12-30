pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

Global.Dialog {
    id: editor
    signal presetAdded()
    Material.accent: Theme.primary
    property int row: -1
    property var formats: []
    readonly property var pending: formatField.text.toLowerCase().split(/[,\s]+/)
        .map(s => s.replace(/^\./, "")).filter(Boolean)
    readonly property var combined: Array.from(new Set(formats.concat(pending)))
    title: row < 0 ? qsTr("Create Preset") : qsTr("Edit Preset")
    width: Math.min(544, parent.width - 32)
    height: Math.min(implicitHeight, parent.height - 32)
    padding: 0
    topPadding: 0

    function edit(index) {
        row = index
        const preset = index < 0 ? null : Neat.presets.get(index)
        nameField.text = preset?.name ?? ""
        formats = preset ? preset.extensions.split(/,\s*/) : []
        formatField.clear()
        builder.reset(preset?.symbol ?? "file", preset?.tint ?? "")
        open();
        (scroll.contentItem as Flickable).contentY = 0
        nameField.forceActiveFocus()
    }

    function addFormats() {
        formats = combined
        formatField.clear()
        formatField.forceActiveFocus()
    }

    onAccepted: {
        const values = { name: nameField.text.trim(), extensions: combined.join(", "),
                         symbol: builder.symbol, tint: builder.tint }
        if (row < 0) {
            Neat.presets.append(values)
            presetAdded()
        } else {
            Neat.presets.set(row, values)
        }
    }

    header: ColumnLayout {
        spacing: 0
        RowLayout {
            Layout.margins: 16
            Layout.leftMargin: 24
            Label {
                Layout.fillWidth: true
                text: editor.title
                font.pixelSize: Theme.type.titleLarge
            }
            Global.ActionToolButton {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                icon.width: 24; icon.height: 24
                text: qsTr("Close")
                icon.source: "../../assets/icons/x.svg"
                onClicked: editor.reject()
            }
        }
    }

    contentItem: ScrollView {
        id: scroll
        clip: true
        horizontalPadding: 24
        verticalPadding: 4
        contentWidth: availableWidth
        contentHeight: form.implicitHeight
        implicitHeight: contentHeight + topPadding + bottomPadding
        ScrollBar.vertical: Global.ScrollThumb {
            parent: scroll
            x: scroll.width - width - 4
            y: scroll.topPadding
            height: scroll.availableHeight
            minimumSize: Math.min(1, 40 / Math.max(1, height))
        }
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ColumnLayout {
            id: form
            width: scroll.availableWidth
            spacing: 8
            Label {
                text: qsTr("Preset Name")
                font.pixelSize: Theme.type.labelLarge
                color: nameField.activeFocus ? Theme.primary : Theme.surfaceVariantText
            }
            Global.CompactField {
                id: nameField
                fillColor: Theme.dialogInset
                Layout.fillWidth: true
                Accessible.name: qsTr("Preset Name")
                hint: qsTr("e.g. Documents")
                leadingIcon: "../../assets/icons/type.svg"
            }
            PresetIconBuilder {
                id: builder
                Layout.fillWidth: true
                Layout.topMargin: 8
                Layout.bottomMargin: 8
            }
            Label {
                text: qsTr("File Formats")
                font.pixelSize: Theme.type.labelLarge
                color: formatField.activeFocus ? Theme.primary : Theme.surfaceVariantText
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Layout.bottomMargin: 8
                Global.CompactField {
                    id: formatField
                    fillColor: Theme.dialogInset
                    Layout.fillWidth: true
                    Accessible.name: qsTr("File Formats")
                    hint: qsTr("e.g. pdf, docx")
                    onAccepted: editor.addFormats()
                }
                Global.Button {
                    id: addFormatsButton
                    Global.PressFeedback { control: addFormatsButton }
                    Layout.preferredHeight: 40
                    topInset: 0; bottomInset: 0
                    leftPadding: 16; rightPadding: 20
                    spacing: 8
                    icon.source: "../../assets/icons/plus.svg"
                    verticalPadding: 0
                    icon.width: 24; icon.height: 24
                    icon.color: enabled ? Theme.secondaryContainerText : Theme.disabledText
                    text: qsTr("Add")
                    Material.background: enabled ? Theme.secondaryContainer : Theme.disabledContainer
                    Material.foreground: enabled ? Theme.secondaryContainerText : Theme.disabledText
                    Material.elevation: 0
                    enabled: editor.combined.length > editor.formats.length
                    onClicked: editor.addFormats()
                }
            }
            Flow {
                Layout.fillWidth: true
                visible: editor.formats.length > 0
                spacing: 4
                Repeater {
                    model: editor.formats
                    delegate: Global.Button {
                        required property string modelData
                        required property int index
                        text: modelData
                        Accessible.name: qsTr("Remove %1").arg(text)
                        height: 32
                        width: Math.min(implicitContentWidth + leftPadding + rightPadding, form.width)
                        topInset: 0
                        bottomInset: 0
                        leftPadding: 8
                        rightPadding: 8
                        verticalPadding: 0
                        spacing: 4
                        font.pixelSize: Theme.type.labelMedium
                        icon.source: "../../assets/icons/x.svg"
                        icon.width: 16
                        icon.height: 16
                        icon.color: Theme.secondaryContainerText
                        LayoutMirroring.enabled: true
                        Material.background: Theme.secondaryContainer
                        Material.foreground: Theme.secondaryContainerText
                        Material.elevation: 0
                        Material.roundedScale: Theme.radius(Material.SmallScale)
                        onClicked: editor.formats = editor.formats.filter((_, i) => i !== index)
                    }
                }
            }
        }
    }

    footer: ColumnLayout {
        spacing: 0
        RowLayout {
            Layout.alignment: Qt.AlignRight
            Layout.margins: 16
            Layout.rightMargin: 24
            spacing: 8
            Global.Button {
                text: qsTr("Cancel")
                flat: true
                Layout.preferredHeight: 40
                topInset: 0
                bottomInset: 0
                onClicked: editor.reject()
            }
            Global.Button {
                text: editor.row < 0 ? qsTr("Create Preset") : qsTr("Save Changes")
                icon.source: "../../assets/icons/check.svg"
                verticalPadding: 0
                icon.width: 24; icon.height: 24
                spacing: 8
                icon.color: enabled ? Theme.primaryText : Theme.disabledText
                Material.background: enabled ? Theme.primaryFill : Theme.disabledContainer
                Material.foreground: enabled ? Theme.primaryText : Theme.disabledText
                Material.elevation: 0
                Layout.preferredHeight: 40
                topInset: 0
                bottomInset: 0
                enabled: nameField.text.trim() !== "" && editor.combined.length > 0
                onClicked: editor.accept()
            }
        }
    }
}
