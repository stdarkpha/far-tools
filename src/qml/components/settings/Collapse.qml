import QtQuick
import QtQuick.Layouts

// Height and opacity move together; content leaves the layout once collapsed.
Item {
    id: collapse
    required property bool shown
    default property alias content: body.data
    Layout.fillWidth: true
    implicitHeight: shown ? body.implicitHeight : 0
    opacity: shown ? 1 : 0
    visible: shown || height > 0
    enabled: shown
    clip: true
    Behavior on implicitHeight {
        NumberAnimation {
            duration: 400
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on opacity {
        NumberAnimation {
            duration: 400
            easing.type: Easing.InOutCubic
        }
    }
    ColumnLayout {
        id: body
        width: parent.width
        spacing: 0
    }
}
