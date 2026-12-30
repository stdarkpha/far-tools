import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Effects
import QtQuick.Layouts
import fartools
import "../../composables"
import "../global" as Global

ColumnLayout {
    id: about
    spacing: 16

    component Body: Label {
        Layout.fillWidth: true
        Layout.maximumWidth: 640
        wrapMode: Text.WordWrap
        font.pixelSize: Theme.type.labelLarge
        lineHeight: 1.3
    }
    component LinkButton: ActionButton {
        id: link
        required property string url
        Accessible.role: Accessible.Link
        Accessible.description: url
        onClicked: Qt.openUrlExternally(url)
        Global.HoverTip {
            text: link.url
        }
    }

    Image {
        id: banner
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(120, about.width * 396 / 1920)
        source: "../../assets/banner.jpg"
        fillMode: Image.PreserveAspectCrop
        mipmap: true
        Accessible.role: Accessible.Graphic
        Accessible.name: qsTr("FarTools banner")
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: mask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
        Rectangle {
            id: mask
            anchors.fill: parent
            radius: Theme.radius(16)
            visible: false
            layer.enabled: true
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0

        SettingRow {
            title: qsTr("About FarTools")
            hint: qsTr("Version %1").arg(Backend.version())
            Body {
                text: qsTr("Many file tools, one shortcut. Organize, sync, find duplicates, bulk rename, analyze disk space, pick random files and convert, right from your file manager.")
            }
            Body {
                text: qsTr("Everything runs on your computer. Your files are never uploaded.")
                color: Theme.surfaceVariantText
            }
        }
        SettingRow {
            title: qsTr("Author")
            hint: qsTr("Design and development.")
            Body {
                text: "Farouq Simabua"
                font.pixelSize: Theme.type.titleMedium
                font.weight: Font.DemiBold
            }
            RowLayout {
                spacing: 8
                LinkButton {
                    text: "GitHub"
                    icon.source: "../../assets/icons/github.svg"
                    url: "https://github.com/stdarkpha"
                }
                LinkButton {
                    text: "Facebook"
                    icon.source: "../../assets/icons/facebook.svg"
                    url: "https://www.facebook.com/farouq.simabua/"
                }
            }
        }
        SettingRow {
            title: qsTr("Open source")
            hint: qsTr("MIT License")
            Body {
                text: qsTr("Built with Rust and Qt Quick. Bug reports, ideas and code are welcome.")
            }
            LinkButton {
                text: qsTr("Source code")
                icon.source: "../../assets/icons/code.svg"
                url: "https://github.com/stdarkpha/far-tools"
            }
        }
    }
}
