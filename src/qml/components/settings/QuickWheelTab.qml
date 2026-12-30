import QtQuick
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

// ponytail: only Neat grouping is real; the other controls are UI only and mirror QuickWheel.qml. Wire up after design review.
ColumnLayout {
    spacing: 0

    SettingRow {
        title: qsTr("Shortcut")
        hint: qsTr("Opens the quick wheel.")
        RowLayout {
            spacing: 8
            Badge {
                text: "Alt + `"
                tint: Theme.primary
                font.pixelSize: Theme.type.labelLarge
            }
            ActionButton {
                text: qsTr("Change")
                icon.source: "../../assets/icons/pencil.svg"
            }
        }
    }
    SettingRow {
        title: qsTr("Neat grouping")
        hint: qsTr("What happens to files grouped from the wheel.")
        Segmented {
            id: method
            readonly property var values: ["ask", "copy", "move"]
            Layout.fillWidth: true
            model: [
                {
                    text: qsTr("Ask every time")
                },
                {
                    text: qsTr("Copy")
                },
                {
                    text: qsTr("Move")
                }
            ]
            // Follows "Don't ask again" in the wheel, even while this tab is open.
            Binding on current {
                value: Math.max(0, method.values.indexOf(Neat.settings.wheelMethod))
            }
            onCurrentChanged: Neat.settings.wheelMethod = values[current]
        }
    }
    SliderRow {
        title: qsTr("Size")
        hint: qsTr("Diameter of the wheel.")
        from: 280
        to: 480
        stepSize: 8
        value: 352
        suffix: " px"
    }
    SettingRow {
        title: qsTr("Blur")
        hint: qsTr("Blurs what is behind the wheel, where the desktop supports it.")
        Global.Switch {
            checked: true
            Accessible.name: qsTr("Blur")
        }
    }
    SliderRow {
        title: qsTr("Gap")
        hint: qsTr("Space between slices.")
        from: 0
        to: 24
        stepSize: 2
        value: 8
        suffix: " px"
    }
    SliderRow {
        title: qsTr("Opacity")
        hint: qsTr("Opacity of the slices.")
        from: 20
        to: 100
        stepSize: 4
        value: 48
        suffix: "%"
    }
    SettingRow {
        title: qsTr("Preview")
        hint: qsTr("Try the wheel with these settings.")
        ActionButton {
            text: qsTr("Preview radial menu")
            icon.source: "../../assets/icons/wheel.svg"
        }
    }
}
