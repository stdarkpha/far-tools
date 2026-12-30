pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "." as Global

RowLayout {
    id: controls
    property alias hint: search.hint
    property alias editing: search.activeFocus
    property alias query: search.text
    property int sortIndex: 0
    property int controlHeight: 32
    property var options: []
    signal sorted(int index)

    spacing: 12
    Global.CompactField {
        id: search
        Layout.preferredHeight: controls.controlHeight
        Layout.fillWidth: true
        hint: qsTr("Search files…")
        searchField: true
        compact: true
        rightPadding: length ? 32 : 16
        Global.ActionToolButton {
            visible: search.length > 0
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: controls.controlHeight
            height: controls.controlHeight
            text: qsTr("Clear search")
            icon.source: "../../assets/icons/x.svg"
            icon.width: 16
            icon.height: 16
            onClicked: search.clear()
        }
    }
    Global.ComboBox {
        compact: true
        leftPadding: 12
        currentIndex: controls.sortIndex
        onActivated: index => controls.sorted(index)
        Layout.preferredWidth: 168
        Layout.preferredHeight: controls.controlHeight
        Accessible.name: qsTr("Sort files")
        popup.width: 208
        model: controls.options
    }
}
