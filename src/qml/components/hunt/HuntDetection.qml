pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

ColumnLayout {
    id: detection
    property bool inlineMode: false
    property int preset: 2
    readonly property var presets: [qsTr("Quick"), qsTr("Strict"), qsTr("Balanced"), qsTr("Similar"), qsTr("Custom")]
    readonly property var config: ({ preset, quick: preset === 0, threshold: Math.round(distance.value), aspect: Math.round(aspect.value) })
    readonly property string description: [qsTr("Only byte-identical image files."), qsTr("Near-identical photos with small changes."), qsTr("Recommended for resized or re-encoded photos."), qsTr("Broader matches for edits and burst shots."), qsTr("Higher values allow more differences.")][preset]
    spacing: 8
    function load(previous) {
        preset = previous?.preset ?? 2;
        distance.value = previous?.threshold ?? 12;
        aspect.value = previous?.aspect ?? 15;
    }
    function select(index) {
        preset = index;
        if (index !== 4) {
            distance.value = [0, 6, 12, 18][index];
            aspect.value = [0, 5, 15, 25][index];
        }
    }
    Label {
        visible: detection.inlineMode
        text: qsTr("Detection preset")
        font.pixelSize: Theme.type.labelMedium
    }
    RowLayout {
        visible: detection.inlineMode
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: detection.presets
            Global.Button {
                id: choice
                required property int index
                required property string modelData
                readonly property bool current: detection.preset === index
                Layout.preferredHeight: 28
                Layout.fillWidth: true
                leftPadding: 8
                rightPadding: 8
                verticalPadding: 0
                topInset: 0
                bottomInset: 0
                text: modelData
                font.pixelSize: Theme.type.labelMedium
                Material.background: current ? Theme.primaryContainer : Theme.surfaceContainerHigh
                Material.foreground: current ? Theme.primaryContainerText : Theme.surfaceText
                Material.elevation: 0
                Accessible.selected: current
                Global.PressFeedback { control: choice; pressedScale: 0.94 }
                onClicked: detection.select(index)
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        Global.ComboBox {
            visible: !detection.inlineMode
            Layout.preferredWidth: 144
            compact: true
            Accessible.name: qsTr("Detection preset")
            model: detection.presets
            currentIndex: detection.preset
            onActivated: index => detection.select(index)
        }
        Label {
            Layout.fillWidth: true
            text: detection.description
            font.pixelSize: Theme.type.bodySmall
            color: Theme.surfaceVariantText
            wrapMode: Text.WordWrap
        }
    }
    RowLayout {
        visible: detection.preset === 4
        Layout.fillWidth: true
        spacing: 16
        Tolerance {
            id: distance
            title: qsTr("Hash distance")
            to: 30
            suffix: value === 0 ? qsTr(" · Same hash") : value <= 5 ? qsTr(" · Near-identical") : value <= 10 ? qsTr(" · Very similar") : value <= 20 ? qsTr(" · Similar") : qsTr(" · Loose")
            Material.accent: value <= 5 ? Theme.primary : value <= 15 ? Theme.tertiary : Theme.error
        }
        Tolerance {
            id: aspect
            title: qsTr("Aspect tolerance")
            to: 50
            suffix: "%"
        }
    }
    component Tolerance: ColumnLayout {
        id: field
        required property string title
        property string suffix: ""
        property alias value: slider.value
        property alias to: slider.to
        Layout.fillWidth: true
        spacing: 0
        Label {
            text: field.title + ": " + Math.round(slider.value) + field.suffix
            font.pixelSize: Theme.type.labelMedium
        }
        Slider {
            id: slider
            Layout.fillWidth: true
            Accessible.name: field.title
            stepSize: 1
            snapMode: Slider.SnapOnRelease
        }
    }
}
