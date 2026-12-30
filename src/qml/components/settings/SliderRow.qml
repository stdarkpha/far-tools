import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../global" as Global

SettingRow {
    id: row
    property alias from: slider.from
    property alias to: slider.to
    property alias stepSize: slider.stepSize
    property alias value: slider.value
    property string suffix

    RowLayout {
        spacing: 12
        Global.Slider {
            id: slider
            Layout.fillWidth: true
            Layout.maximumWidth: 360
            snapMode: Slider.SnapAlways
            Accessible.name: row.title
        }
        Badge {
            Layout.preferredWidth: 56
            horizontalAlignment: Text.AlignHCenter
            text: Math.round(slider.value) + row.suffix
        }
    }
}
