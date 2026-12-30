pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

Global.Dialog {
    id: dialog
    title: qsTr("Choose duplicate scan mode")
    implicitWidth: 568
    padding: 24
    focus: true
    property var folders: []
    signal scan(var options)
    function choose(urls, previous) {
        folders = Array.from(new Set(Array.from(urls, url => url.toString())));
        if (!folders.length)
            return;
        files.checked = !previous?.visual;
        photos.checked = !!previous?.visual;
        detection.load(previous);
        open();
    }
    onAccepted: scan(Object.assign({ folders, visual: photos.checked }, detection.config))
    standardButtons: Dialog.Cancel | Dialog.Ok
    onOpened: {
        standardButton(Dialog.Ok).text = qsTr("Start scan");
        standardButton(Dialog.Ok).Material.foreground = Theme.primary;
    }
    contentItem: ColumnLayout {
        spacing: 12
        RowLayout {
            Layout.fillWidth: true
            Label {
                text: dialog.folders.length === 1 ? qsTr("1 folder") : qsTr("%1 folders").arg(dialog.folders.length)
                color: Theme.primary
                font.pixelSize: Theme.type.labelMedium
                leftPadding: 12
                rightPadding: 12
                topPadding: 6
                bottomPadding: 6
                background: Rectangle {
                    radius: Theme.pill(height)
                    color: Qt.alpha(Theme.primary, 0.12)
                }
            }
            Label {
                Layout.fillWidth: true
                text: dialog.folders.map(url => Neat.displayPath(url)).join("  ·  ")
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                font.pixelSize: Theme.type.bodySmall
                color: Theme.surfaceVariantText
                HoverHandler {
                    id: pathsHover
                }
                Global.HoverTip {
                    visible: pathsHover.hovered
                    text: dialog.folders.map(url => Neat.displayPath(url)).join("\n")
                }
            }
        }
        RowLayout {
            spacing: 12
            Global.ModeCard {
                id: files
                animateSelection: dialog.opened
                text: qsTr("Regular duplicate")
                icon.source: "../../assets/icons/document-duplicate.svg"
                description: qsTr("Find identical files by comparing their contents, even if names differ.")
            }
            Global.ModeCard {
                id: photos
                animateSelection: dialog.opened
                text: qsTr("Photo similarity")
                icon.source: "../../assets/icons/image.svg"
                description: qsTr("Compare photos visually, including resized and recompressed copies.")
            }
        }
        HuntDetection {
            id: detection
            visible: photos.checked
            Layout.fillWidth: true
        }
    }
}
