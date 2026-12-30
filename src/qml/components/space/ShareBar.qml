pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../composables"

// Gradient fill up to a knob, ticks for the rest.
ProgressBar {
    id: bar
    required property color tint
    readonly property real knobX: Math.round(visualPosition * (width - 6))
    padding: 0
    background: null
    contentItem: Item {
        Rectangle {
            y: 4
            width: Math.max(0, bar.knobX - 1)
            height: 16
            radius: Math.min(4, width / 2)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: Qt.lighter(bar.tint, 1.5)
                }
                GradientStop {
                    position: 0.6
                    color: bar.tint
                }
                GradientStop {
                    position: 1
                    color: Qt.tint(bar.tint, Qt.alpha(Theme.folderGlyph, 0.4))
                }
            }
        }
        Repeater {
            model: Math.floor(bar.width / 5)
            Rectangle {
                required property int index
                x: bar.width - 2 - index * 5
                visible: x >= bar.knobX + 10
                y: 6
                width: 2
                height: 12
                radius: 1
                color: Theme.outlineVariant
            }
        }
        Rectangle {
            x: bar.knobX + 2
            width: 2
            height: 20
            radius: 1
            color: bar.tint
        }
        Rectangle {
            x: bar.knobX
            y: 2
            width: 6
            height: 6
            radius: 3
            color: bar.tint
        }
    }
}
