pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

Global.Dialog {
    id: dialog
    required property ScannedFiles files
    property string structure
    property string destination
    width: 480
    focus: true

    function choose(layout, label) {
        structure = layout
        title = label
        copy.checked = true
        destination = ""
        open()
    }

    onAccepted: {
        const selected = files.files.filter(file => files.selectedSet.has(file.url))
            .map(file => ({ url: file.url, category: file.preset.name }))
        Neat.process(destination, structure, move.checked, selected)
    }

    Dialogs.FolderDialog {
        id: picker
        title: qsTr("Choose destination folder")
        onAccepted: dialog.destination = selectedFolder.toString()
    }

    contentItem: ColumnLayout {
        spacing: 12
        Label {
            text: qsTr("%1 files selected").arg(dialog.files.selected.length)
            font.pixelSize: Theme.type.titleMedium
        }
        RowLayout {
            RadioButton { id: copy; text: qsTr("Copy"); checked: true }
            RadioButton { id: move; text: qsTr("Move") }
        }
        Global.Button {
            text: qsTr("Choose destination")
            icon.source: "../../assets/icons/folder.svg"
            onClicked: picker.open()
        }
        Label {
            Layout.fillWidth: true
            visible: !!dialog.destination
            text: Neat.displayPath(dialog.destination)
            textFormat: Text.PlainText
            wrapMode: Text.WrapAnywhere
            maximumLineCount: 3
            elide: Text.ElideMiddle
            font.pixelSize: Theme.type.labelLarge
        }
        Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            font.pixelSize: Theme.type.bodySmall
            color: Theme.surfaceVariantText
            text: (dialog.structure === "category" ? qsTr("Creates one folder per preset.")
                : dialog.structure === "extension" ? qsTr("Creates folders like .pdf and .jpg, or no_ext for files without extensions.")
                : qsTr("Places files directly in the destination.")) + " " + qsTr("Existing files are skipped.")
        }
        Label {
            visible: move.checked
            text: qsTr("Moving removes the originals from their current folders.")
            font.pixelSize: Theme.type.bodySmall
            color: Theme.error
        }
    }
    footer: DialogButtonBox {
        background: null
        Global.Button { text: qsTr("Cancel"); flat: true; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole }
        Global.Button {
            text: move.checked ? qsTr("Move files") : qsTr("Copy files")
            enabled: !!dialog.destination && dialog.files.selected.length > 0 && !Neat.busy
            highlighted: true
            DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
        }
    }
}
