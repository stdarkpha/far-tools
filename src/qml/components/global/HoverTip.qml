pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Templates as T
import "../../composables"

ToolTip {
    id: tip
    // Let clicks and hover reach whatever is behind the tip: an empty hit-test mask
    // on the popup item (`enabled: false` still swallows clicks).
    readonly property QtObject passThrough: QtObject {
        function contains(point: point): bool {
            return false;
        }
    }
    Component.onCompleted: contentItem.parent.containmentMask = passThrough
    readonly property T.AbstractButton button: parent as T.AbstractButton
    visible: !!button && button.enabled && button.hovered
    text: button ? button.text : ""
    font.pixelSize: Theme.type.labelMedium
    horizontalPadding: 12
    verticalPadding: 8
    y: -implicitHeight - 8
    contentItem: Text {
        text: tip.text
        textFormat: Text.PlainText
        font: tip.font
        color: Theme.surfaceText
        wrapMode: Text.Wrap
    }
    background: Rectangle {
        radius: Theme.radius(12)
        color: Theme.surfaceContainerHigh
    }
}
