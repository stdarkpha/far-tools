pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Controls.Material
import "../../composables"
import "." as Global

QQC.Dialog {
    id: control
    parent: QQC.Overlay.overlay
    anchors.centerIn: parent
    modal: true
    Material.roundedScale: Theme.radius(Material.ExtraLargeScale)
    Material.elevation: 0
    Material.background: Theme.dialogSurface
    Material.foreground: Theme.surfaceText

    // Keep one continuous surface behind the title, content and actions.
    header: QQC.Label {
        text: control.title
        visible: text.length > 0
        wrapMode: Text.Wrap
        padding: 24
        bottomPadding: 0
        font.pixelSize: Theme.type.titleLarge
        background: null
    }
    footer: QQC.DialogButtonBox {
        visible: count > 0
        background: null
        delegate: Global.Button {
            flat: true
        }
    }

    // Material's default dim layer doesn't use the desktop accent.
    QQC.Overlay.modal: Rectangle {
        color: Theme.scrim
        Behavior on opacity {
            NumberAnimation {
                duration: 150
            }
        }
    }
}
