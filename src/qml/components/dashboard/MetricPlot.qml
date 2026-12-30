pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

Item {
    id: plot
    required property var metric
    clip: true
    readonly property real step: width / (metric.capacity - 3)
    // Split at missing driver readings rather than plotting them as zero.
    readonly property var lines: {
        if (!visible)
            return [];
        const out = [];
        let line = null;
        metric.samples.forEach((sample, i) => {
            if (sample == null) {
                line = null;
                return;
            }
            if (!line)
                out.push(line = []);
            const level = Math.min(1, sample / metric.peak);
            line.push(Qt.point(width - (metric.capacity - 1 - i) * step, height - 2 - (height - 4) * level));
        });
        return out.filter(points => points.length > 1);
    }
    readonly property var areas: lines.map(points => points.concat([Qt.point(points[points.length - 1].x, height), Qt.point(points[0].x, height), points[0]]))
    Shape {
        x: metric.lag * plot.step
        width: plot.width
        height: plot.height
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                y2: plot.height
                GradientStop {
                    position: 0
                    color: Qt.alpha(metric.tint, 0.32)
                }
                GradientStop {
                    position: 1
                    color: Qt.alpha(metric.tint, 0)
                }
            }
            PathMultiline {
                paths: plot.areas
            }
        }
        ShapePath {
            strokeWidth: 2
            strokeColor: metric.tint
            fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin
            PathMultiline {
                paths: plot.lines
            }
        }
    }
}
