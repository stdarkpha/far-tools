import QtQuick
import QtQuick.Controls
import "../../composables"

// Qt has no Chip; a padded Label is enough for static text.
Label {
    id: badge
    property color tint: Theme.surfaceVariantText
    leftPadding: 8
    rightPadding: 8
    topPadding: 4
    bottomPadding: 4
    textFormat: Text.PlainText
    font.pixelSize: Theme.type.labelMedium
    color: tint
    background: Rectangle {
        radius: Theme.pill(height)
        color: Qt.alpha(badge.tint, 0.12)
    }
}
