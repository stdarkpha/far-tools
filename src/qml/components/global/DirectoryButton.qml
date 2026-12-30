pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import "../../composables"
import "." as Global

Global.Button {
    id: chip
    required property string modelData
    required property int index
    property bool removable: false
    property bool replaceable: false
    signal replaceRequested()
    property bool numbered: false
    signal removeRequested()
    signal openFailed(string message)

    width: Math.min(ListView.view?.width ?? implicitWidth, implicitWidth)
    height: 28
    topInset: 0
    bottomInset: 0
    verticalPadding: 0
    leftPadding: 12
    rightPadding: (removable || replaceable ? 4 : 12) + (removable ? 28 : 0) + (replaceable ? 28 : 0)
    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    font.pixelSize: Theme.type.labelMedium
    Material.background: Theme.surfaceContainerHigh
    Material.elevation: 0
    text: (numbered ? "[" + (index + 1) + "] " : "") + Neat.displayPath(modelData)
    contentItem: Label {
        text: chip.text
        textFormat: Text.PlainText
        font: chip.font
        elide: Text.ElideMiddle
        verticalAlignment: Text.AlignVCenter
    }
    HoverTip {}
    PressFeedback { control: chip; pressedScale: 0.96 }
    onClicked: if (!Qt.openUrlExternally(modelData)) openFailed(qsTr("Could not open the folder."))

    ActionToolButton {
        visible: chip.replaceable
        anchors.right: parent.right
        anchors.rightMargin: chip.removable ? 28 : 0
        anchors.verticalCenter: parent.verticalCenter
        width: 28
        height: 28
        text: qsTr("Replace folder")
        icon.source: "../../assets/icons/folder-search.svg"
        icon.width: 16
        icon.height: 16
        HoverTip {}
        onClicked: chip.replaceRequested()
    }
    ActionToolButton {
        id: removeButton
        visible: chip.removable
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 28
        height: 28
        pressedScale: 0.92
        text: qsTr("Remove folder")
        icon.source: "../../assets/icons/x.svg"
        icon.width: 16
        icon.height: 16
        HoverTip {}
        onClicked: chip.removeRequested()
    }
}
