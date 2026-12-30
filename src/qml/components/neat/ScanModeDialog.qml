pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import QtQuick.Layouts
import "../../composables"
import "../../utils"
import "../global" as Global

Global.Dialog {
    id: dialog
    title: qsTr("Choose Scan Mode")
    width: 560
    padding: 24
    focus: true
    property var folders: []

    function choose(urls) {
        folders = Neat.foldersWith(urls)
        if (folders.length === Neat.pending.length) return
        deep.checked = Neat.deepScan
        surface.checked = !Neat.deepScan
        open()
    }

    onAccepted: Neat.scan(folders, deep.checked)
    onClosed: folders = []

    header: RowLayout {
        Label {
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.topMargin: 16
            text: dialog.title
            font.pixelSize: Theme.type.titleLarge
        }
        Global.ActionToolButton {
            Layout.rightMargin: 16
            Layout.topMargin: 16
            text: qsTr("Close")
            icon.source: "../../assets/icons/x.svg"
            onClicked: dialog.reject()
        }
    }

    contentItem: ColumnLayout {
        spacing: 8
        Label {
            text: qsTr("Select scan mode for %n folder(s):", "", dialog.folders.length)
            font.pixelSize: Theme.type.bodySmall
            color: Theme.surfaceVariantText
        }
        ListView {
            id: list
            Layout.fillWidth: true
            spacing: 4
            Layout.preferredHeight: Math.max(0, Math.min(count, 3) * (32 + spacing) - spacing)
            clip: true
            model: dialog.folders
            ScrollBar.vertical: Global.ScrollThumb {}
            delegate: Pane {
                id: folderBadge
                required property string modelData
                readonly property string path: Neat.displayPath(modelData)
                width: Math.min(implicitWidth, list.width - 12)
                height: 32
                horizontalPadding: 12
                verticalPadding: 4
                Material.background: Theme.dark ? Qt.tint(Theme.dialogSurface, Utils.alpha(Theme.primary, 0.14)) : Theme.surface
                Material.roundedScale: Theme.custom ? Math.floor(Theme.pill(height)) : Material.FullScale
                Material.elevation: 0
                contentItem: Impl.IconLabel {
                    alignment: Qt.AlignLeft | Qt.AlignVCenter
                    spacing: 8
                    icon.source: "../../assets/icons/folder.svg"
                    icon.width: 16; icon.height: 16
                    icon.color: Theme.primary
                    color: Theme.primary
                    font.pixelSize: Theme.type.labelMedium
                    text: folderBadge.path.replace(/\/+$/, "").split("/").pop() || folderBadge.path
                }
                HoverHandler { id: hover }
                Global.HoverTip { visible: hover.hovered; text: folderBadge.path }
            }
        }
        RowLayout {
            Layout.topMargin: 8
            spacing: 12
            Global.ModeCard {
                animateSelection: dialog.opened
                id: surface
                text: qsTr("Folder Surface / Root Only")
                icon.source: "../../assets/icons/folder.svg"
                description: qsTr("Scans only top-level files directly inside each root folder.")
            }
            Global.ModeCard {
                animateSelection: dialog.opened
                id: deep
                text: qsTr("Deep Scan")
                icon.source: "../../assets/icons/layers.svg"
                description: qsTr("Scans recursively through all subfolders inside each directory.")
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
            text: qsTr("Start Scan")
            Material.background: Theme.primaryFill
            Material.foreground: Theme.primaryText
            Material.elevation: 0
            DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
        }
    }
}
