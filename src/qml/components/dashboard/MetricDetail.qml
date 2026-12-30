pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../global" as Global
import "../../composables"
import "Metrics.js" as Metrics

Popup {
    id: detail
    required property Repeater cards
    required property var times
    property Item selected
    property rect origin
    property real progress: 0
    parent: Overlay.overlay
    width: parent.width
    height: parent.height
    padding: 0
    modal: true
    dim: false
    focus: true
    closePolicy: Popup.CloseOnEscape
    Material.elevation: 0
    Material.theme: Theme.dark ? Material.Dark : Material.Light
    Material.foreground: Theme.surfaceText
    background: Rectangle {
        // Halve the desktop contribution on top of the window's existing tint.
        color: Qt.alpha(Theme.surface, 0.5 * detail.progress)
    }
    function showMetric(card) {
        selected = card;
        const plot = card.chart;
        origin = plot.mapToItem(parent, 0, 0, plot.width, plot.height);
        if (!visible)
            open();
    }
    enter: Transition {
        NumberAnimation {
            target: detail
            property: "progress"
            to: 1
            duration: 400
            easing.type: Easing.InOutCubic
        }
    }
    exit: Transition {
        NumberAnimation {
            target: detail
            property: "progress"
            to: 0
            duration: 400
            easing.type: Easing.InOutCubic
        }
    }
    contentItem: Loader {
        active: detail.visible && !!detail.selected
        sourceComponent: Item {
            id: view
            readonly property var card: detail.selected
            readonly property bool narrow: width < 800
            readonly property int inset: narrow ? 16 : 32
            readonly property string device: [card.snapshot.cpuName, card.snapshot.gpuName, Metrics.bytes(card.snapshot.totalRam), qsTr("Read + write"), card.snapshot.interfaces?.join(', ')][card.index] ?? ''

            ColumnLayout {
                id: sidebar
                x: view.inset
                width: view.narrow ? 136 : 216
                anchors.verticalCenter: parent.verticalCenter
                height: Math.min(parent.height - 32, 432)
                spacing: 8
                opacity: detail.progress
                Repeater {
                    model: detail.cards.count
                    ItemDelegate {
                        id: choice
                        required property int index
                        readonly property var card: detail.cards.itemAt(index)
                        visible: card.available
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 1
                        padding: 12
                        text: card.title
                        highlighted: view.card === card
                        onClicked: detail.showMetric(card)
                        background: Global.RoundedState {
                            control: choice
                            color: Qt.alpha(choice.card.tint, choice.highlighted ? 0.14 : 0)
                            Behavior on color {
                                ColorAnimation {
                                    duration: 400
                                }
                            }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 4
                                height: parent.height / 2
                                radius: 2
                                visible: choice.highlighted
                                color: choice.card.tint
                            }
                        }
                        contentItem: RowLayout {
                            spacing: 8
                            Column {
                                Layout.fillWidth: true
                                Label {
                                    text: choice.text
                                    font.pixelSize: Theme.type.labelLarge
                                    font.weight: Font.DemiBold
                                }
                                Label {
                                    text: choice.card.reading
                                    color: Theme.surfaceVariantText
                                    font.pixelSize: Theme.type.labelMedium
                                }
                            }
                            MetricPlot {
                                metric: choice.card
                                Layout.preferredWidth: view.narrow ? 32 : 80
                                Layout.preferredHeight: 32
                            }
                        }
                    }
                }
            }
            Global.ActionToolButton {
                id: dismiss
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 12
                opacity: detail.progress
                icon.source: "../../assets/icons/x.svg"
                text: qsTr("Close fullscreen")
                Global.HoverTip {}
                onClicked: detail.close()
            }
            Item {
                id: panel
                anchors.left: sidebar.right
                anchors.leftMargin: view.inset
                anchors.right: parent.right
                anchors.rightMargin: view.inset
                anchors.verticalCenter: parent.verticalCenter
                height: Math.min(parent.height - 112, 600)
                opacity: detail.progress
                Column {
                    id: heading
                    width: parent.width
                    spacing: 4
                    Label {
                        width: parent.width
                        text: view.card.title + (view.device ? '  ·  ' + view.device : '')
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Theme.surfaceVariantText
                        font.pixelSize: Theme.type.titleMedium
                    }
                    Label {
                        text: view.card.reading
                        color: view.card.tint
                        font.pixelSize: Theme.type.headlineMedium
                        font.weight: Font.DemiBold
                    }
                    Label {
                        text: view.card.subtitle
                        font.pixelSize: Theme.type.labelLarge
                    }
                }
                Item {
                    id: grid
                    anchors.top: heading.bottom
                    anchors.topMargin: 32
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 32
                    width: parent.width
                    Repeater {
                        model: 5
                        Rectangle {
                            required property int index
                            y: grid.height * index / 4
                            width: grid.width
                            height: 1
                            color: Qt.alpha(Theme.outlineVariant, 0.48)
                        }
                    }
                    Label {
                        anchors.bottom: parent.top
                        anchors.right: parent.right
                        text: view.card.index < 3 ? '100%' : Metrics.rate(view.card.target)
                        color: Theme.surfaceVariantText
                        font.pixelSize: Theme.type.labelMedium
                    }
                    Repeater {
                        model: 5
                        Label {
                            required property int index
                            anchors.top: grid.bottom
                            anchors.topMargin: 8
                            x: (grid.width - width) * index / 4
                            readonly property var time: detail.times[detail.times.length - 1 - Math.round((4 - index) * 59 / 4)]
                            text: time == null ? '' : Qt.formatTime(new Date(time), 'hh:mm:ss')
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.type.labelMedium
                        }
                    }
                }
            }
            // Animate the plot itself from the card, not a scaled screenshot.
            MetricPlot {
                id: graph
                metric: view.card
                function mix(start, end) {
                    return start + (end - start) * detail.progress;
                }
                x: mix(detail.origin.x, panel.x + grid.x)
                y: mix(detail.origin.y, panel.y + grid.y)
                width: mix(detail.origin.width, grid.width)
                height: mix(detail.origin.height, grid.height)
                HoverHandler {
                    id: cursor
                }
                readonly property int sample: Math.min(metric.capacity - 1, Math.round(metric.capacity - 1 - metric.lag - (width - cursor.point.position.x) / step))
                readonly property var stamp: detail.times[detail.times.length - metric.capacity + sample]
                readonly property var reading: metric.samples[sample]
                Item {
                    anchors.fill: parent
                    visible: cursor.hovered && detail.opened && graph.stamp != null && graph.reading != null
                    Rectangle {
                        id: marker
                        x: graph.width - (view.card.capacity - 1 - graph.sample - view.card.lag) * graph.step
                        width: 1
                        height: parent.height
                        color: view.card.tint
                        Rectangle {
                            x: -4
                            y: parent.height - 6 - (parent.height - 4) * Math.min(1, graph.reading / view.card.peak)
                            width: 8
                            height: 8
                            radius: 4
                            color: view.card.tint
                        }
                    }
                    Label {
                        x: marker.x + width + 12 < parent.width ? marker.x + 12 : marker.x - width - 12
                        y: 8
                        padding: 12
                        text: graph.stamp == null ? '' : Qt.formatTime(new Date(graph.stamp), 'hh:mm:ss') + '   ' + (view.card.index < 3 ? Metrics.percent(graph.reading) : Metrics.rate(graph.reading))
                        color: Theme.surfaceText
                        font.pixelSize: Theme.type.labelLarge
                        background: Rectangle {
                            radius: Theme.radius(12)
                            color: Theme.surfaceContainerHigh
                        }
                    }
                }
            }
        }
    }
}
