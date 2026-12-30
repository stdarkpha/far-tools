pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import fartools
import "../../composables"
import "../global" as Global

// ponytail: controls are UI only; only the version and title bar are real. Wire up after design review.
ColumnLayout {
    id: tab
    spacing: 0

    component Toggle: RowLayout {
        id: toggle
        required property string text
        property alias checked: control.checked
        Layout.fillWidth: true
        Layout.maximumWidth: 480
        spacing: 12
        Label {
            Layout.fillWidth: true
            text: toggle.text
            wrapMode: Text.WordWrap
            font.pixelSize: Theme.type.labelLarge
            color: toggle.enabled ? Theme.surfaceText : Theme.disabledText
        }
        Global.Switch {
            id: control
            Accessible.name: toggle.text
        }
    }

    SettingRow {
        title: qsTr("Language")
        hint: qsTr("Language used across the app.")
        Global.ComboBox {
            Layout.fillWidth: true
            Layout.maximumWidth: 240
            Accessible.name: qsTr("Language")
            model: [qsTr("System default"), "English"]
        }
    }
    SettingRow {
        title: qsTr("App version")
        Badge {
            text: "v" + Backend.version()
        }
    }
    SettingRow {
        title: qsTr("Title bar")
        hint: qsTr("Turn off to use the system's title bar and buttons.")
        Toggle {
            text: qsTr("Replace the default title bar")
            checked: Theme.settings.titleBar
            onCheckedChanged: Theme.settings.titleBar = checked
        }
    }
    SettingRow {
        title: qsTr("Updates")
        hint: qsTr("Get new features and fixes.")
        Toggle {
            text: qsTr("Check for updates automatically")
            checked: true
        }
        ActionButton {
            text: qsTr("Check for updates")
            icon.source: "../../assets/icons/sync-rounded.svg"
        }
    }
    SettingRow {
        title: qsTr("Startup")
        hint: qsTr("What happens when you sign in.")
        Toggle {
            id: launch
            text: qsTr("Launch at sign-in")
        }
        Toggle {
            enabled: launch.checked
            text: qsTr("Start hidden in the tray")
        }
    }
    SettingRow {
        title: qsTr("System tray")
        hint: qsTr("Keep the app within reach in the background.")
        Toggle {
            id: trayIcon
            text: qsTr("Show tray icon")
            checked: true
        }
        Toggle {
            enabled: trayIcon.checked
            text: qsTr("Close to tray instead of quitting")
            checked: true
        }
    }
    SettingRow {
        title: qsTr("Cache")
        hint: qsTr("Maximum disk space for temporary data.")
        Global.ComboBox {
            Layout.fillWidth: true
            Layout.maximumWidth: 240
            Accessible.name: qsTr("Cache size limit")
            model: ["256 MB", "512 MB", "1 GB", "2 GB"]
            currentIndex: 1
        }
        ActionButton {
            text: qsTr("Clear cache")
            icon.source: "../../assets/icons/trash.svg"
        }
    }
}
