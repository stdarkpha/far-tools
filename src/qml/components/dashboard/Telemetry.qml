pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../global" as Global
import "../../composables"
import "Metrics.js" as Metrics

RowLayout {
    id: strip
    required property var report
    required property var colors
    readonly property var titles: [qsTr("CPU"), qsTr("GPU"), qsTr("RAM"), qsTr("Disk"), qsTr("Network")]
    readonly property bool compact: width < 700
    Layout.fillHeight: false
    Layout.preferredHeight: compact ? 104 : 120
    spacing: 0
    readonly property real detailProgress: detail.progress
    readonly property bool graphsOnly: detail.visible
    property var times: []
    onReportChanged: {
        if (report.totalRam !== undefined)
            times = times.slice(-61).concat(Date.now());
    }

    MetricDetail {
        id: detail
        cards: metrics
        times: strip.times
    }

    Repeater {
        id: metrics
        model: strip.titles.length
        Rectangle {
            id: metric
            required property int index
            readonly property color tint: strip.colors[index]
            readonly property var snapshot: strip.report
            // 60 visible points plus two that scroll in and out beyond the edges.
            readonly property int capacity: 62
            property var samples: []
            property var value: null
            // How many samples the newest point still sits beyond the right edge.
            property real lag: 0
            readonly property real target: index < 3 ? 100 : Math.max(1, ...samples)
            property real peak: target
            Behavior on peak {
                NumberAnimation {
                    duration: 400
                    easing.type: Easing.OutCubic
                }
            }
            // Only Linux reads the GPU, so only there assume one before the first report.
            readonly property bool available: index !== 1 || !!snapshot.gpuName || snapshot.totalRam === undefined && Qt.platform.os === "linux"
            visible: available
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            readonly property string title: strip.titles[index]
            readonly property string reading: usage.text
            readonly property string subtitle: description.text
            readonly property alias chart: plot
            topLeftRadius: index === 0 ? Theme.radius(16) : 0
            bottomLeftRadius: topLeftRadius
            topRightRadius: index === metrics.count - 1 ? Theme.radius(16) : 0
            bottomRightRadius: topRightRadius

            gradient: Gradient {
                GradientStop {
                    position: 0.4
                    color: Theme.panel
                }
                GradientStop {
                    position: 1
                    color: Qt.tint(Theme.panel, Qt.alpha(metric.tint, 0.28))
                }
            }

            onSnapshotChanged: {
                const r = snapshot;
                if (r.totalRam === undefined)
                    return;
                append([r.cpu, r.gpu, r.totalRam ? 100 * r.ram / r.totalRam : null, Metrics.total(r.read, r.write), Metrics.total(r.rx, r.tx)][index]);
            }
            function append(number) {
                value = number;
                if (!samples.length) {
                    // Flat lead-in from the first real reading, so the line spans the card at once.
                    if (number != null)
                        samples = Array(capacity).fill(number);
                    return;
                }
                samples = samples.slice(1).concat(number);
                scroll.stop();
                lag = Math.min(lag, 0.5) + 1;
                scroll.start();
            }
            NumberAnimation {
                id: scroll
                target: metric
                property: "lag"
                to: 0
                // Slightly over the 1 s sample period, so a late sample never stalls the line.
                duration: 1100
            }

            ColumnLayout {
                id: info
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: strip.compact ? 8 : 12
                spacing: 0
                RowLayout {
                    spacing: strip.compact ? 4 : 8
                    Rectangle {
                        visible: metric.width >= 108
                        implicitWidth: 8
                        implicitHeight: 8
                        radius: 4
                        color: metric.tint
                    }
                    Label {
                        text: metric.title
                        color: Theme.surfaceVariantText
                        font.weight: Font.DemiBold
                        font.pixelSize: Theme.type.labelMedium
                    }
                }
                Label {
                    id: usage
                    Layout.fillWidth: true
                    font.pixelSize: strip.compact ? Theme.type.titleMedium : Theme.type.titleLarge
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: Theme.type.labelLarge
                    color: Theme.surfaceText
                    text: metric.index < 2 ? Metrics.percent(metric.value) : metric.index === 2 ? Metrics.bytes(metric.snapshot.ram) : Metrics.rate(metric.value)
                }
                Label {
                    id: description
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    color: Theme.surfaceVariantText
                    elide: Text.ElideRight
                    font.pixelSize: Theme.type.bodySmall
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 8
                    text: {
                        const d = metric.snapshot;
                        switch (metric.index) {
                        case 0:
                            return (d.frequency ? (d.frequency / 1000).toFixed(2) + ' GHz' : '—') + ' · ' + Metrics.celsius(d.cpuTemp);
                        case 1:
                            return Metrics.bytes(d.vram) + ' / ' + Metrics.bytes(d.totalVram) + ' · ' + Metrics.celsius(d.gpuTemp);
                        case 2:
                            return d.totalRam ? Math.round(metric.value) + '% / ' + Metrics.bytes(d.totalRam) : '—';
                        case 3:
                            return qsTr("Read %1").arg(Metrics.rate(d.read));
                        default:
                            return qsTr("↓ %1  ↑ %2").arg(Metrics.bytes(d.rx)).arg(Metrics.bytes(d.tx));
                        }
                    }
                }
            }
            // Divider, and this metric's slice of the outline around the strip.
            Rectangle {
                visible: Theme.cardBorderWidth > 0 && metric.index > 0
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                z: 1
                width: Theme.cardBorderWidth
                color: Theme.lineColor
            }
            Item {
                anchors.fill: parent
                visible: Theme.cardBorderWidth > 0
                clip: true
                z: 1
                Rectangle {
                    x: -metric.x
                    width: strip.width
                    height: parent.height
                    radius: Theme.radius(16)
                    color: "transparent"
                    border.width: Theme.cardBorderWidth
                    border.color: Theme.cardBorder
                }
            }
            HoverHandler {
                id: hover
            }
            Global.ActionToolButton {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 4
                width: 24
                height: 24
                padding: 0
                icon.source: "../../assets/icons/fullscreen.svg"
                icon.width: 16
                icon.height: 16
                icon.color: Theme.surfaceText
                opacity: hover.hovered || hovered || visualFocus ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: 400
                    }
                }
                text: qsTr("Fullscreen %1").arg(metric.title)
                Global.HoverTip {}
                onClicked: detail.showMetric(metric)
            }
            MetricPlot {
                id: plot
                visible: !detail.opened
                metric: parent
                anchors.top: info.bottom
                anchors.topMargin: 4
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                anchors.left: parent.left
                anchors.right: parent.right
            }
        }
    }
}
