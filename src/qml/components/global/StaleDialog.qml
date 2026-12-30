import QtQuick
import QtQuick.Controls
import "../../composables"
import "." as Global

// Listed files went missing or changed on disk: offers the rescan.
Global.Dialog {
    signal rescan
    title: qsTr("Files changed")
    implicitWidth: 420
    standardButtons: Dialog.Ok | Dialog.Cancel
    onOpened: standardButton(Dialog.Ok).text = qsTr("Rescan")
    onAccepted: rescan()
    contentItem: Label {
        text: qsTr("Some files are missing or changed since they were listed. Rescan to continue.")
        wrapMode: Text.WordWrap
        font.pixelSize: Theme.type.labelLarge
    }
}
