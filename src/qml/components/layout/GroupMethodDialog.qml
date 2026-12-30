pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

// Copy or move, asked by the quick wheel before Neat groups a selection.
Global.Dialog {
    id: dialog
    property int action: 0 // 0 category, 1 extension
    property int count: 0
    property bool folders: false
    signal chosen(int action, string method)
    title: action === 0 ? qsTr("Group by category") : qsTr("Group by extension")
    width: 480
    padding: 24
    focus: true

    function choose(index) {
        action = index;
        copy.checked = true;
        remember.checked = false;
        open();
    }
    onAccepted: {
        const method = move.checked ? "move" : "copy";
        if (remember.checked)
            Neat.settings.wheelMethod = method;
        chosen(action, method);
    }

    contentItem: ColumnLayout {
        spacing: 12
        Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            font.pixelSize: Theme.type.bodySmall
            color: Theme.surfaceVariantText
            text: (dialog.folders ? qsTr("Items selected: %1. Files inside subfolders are not included.") : qsTr("Files selected: %1.")).arg(dialog.count) + " " + qsTr("Existing files are skipped.")
        }
        RowLayout {
            spacing: 12
            Global.ModeCard {
                id: copy
                animateSelection: dialog.opened
                checked: true
                text: qsTr("Copy")
                icon.source: "../../assets/icons/copy-outline.svg"
                description: qsTr("Puts copies in new folders beside the originals.")
            }
            Global.ModeCard {
                id: move
                animateSelection: dialog.opened
                text: qsTr("Move")
                icon.source: "../../assets/icons/folder.svg"
                description: qsTr("Moves the originals into new folders. There is no undo.")
            }
        }
        RowLayout {
            spacing: 4
            Global.SelectBox {
                id: remember
                rowPressed: tap.pressed
                Accessible.name: label.text
            }
            Label {
                id: label
                text: qsTr("Don't ask again")
                font.pixelSize: Theme.type.labelLarge
                TapHandler {
                    id: tap
                    onTapped: remember.toggle()
                }
            }
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                text: qsTr("Change it in Settings > Quick Wheel")
                opacity: remember.checked ? 1 : 0
                Accessible.ignored: !remember.checked
                font.pixelSize: Theme.type.bodySmall
                color: Theme.surfaceVariantText
                Behavior on opacity {
                    NumberAnimation {
                        duration: 200
                    }
                }
            }
        }
    }

    footer: DialogButtonBox {
        background: null
        horizontalPadding: 24
        bottomPadding: 16
        Global.Button {
            flat: true
            text: qsTr("Cancel")
            DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
        }
        Global.Button {
            focus: true
            text: move.checked ? qsTr("Move files") : qsTr("Copy files")
            Material.background: Theme.primaryFill
            Material.foreground: Theme.primaryText
            Material.elevation: 0
            DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
        }
    }
}
