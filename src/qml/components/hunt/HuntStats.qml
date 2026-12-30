pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

GridLayout {
    id: stats
    required property HuntReview review
    readonly property bool visual: review.options.visual
    columns: stats.visual ? (width >= 540 ? 4 : 2) : (width >= 620 ? 5 : width >= 380 ? 3 : 2)
    uniformCellWidths: true
    columnSpacing: 8
    rowSpacing: 12
    Global.Stat {
        symbol: "../../assets/icons/copy-outline.svg"
        value: stats.review.report.groups.length.toLocaleString(Qt.locale(), 'f', 0)
        title: stats.visual ? qsTr("Visual Groups") : qsTr("Dupe Groups")
    }
    Global.Stat {
        symbol: "../../assets/icons/files-outline.svg"
        accent: Theme.secondary
        value: stats.review.copies.toLocaleString(Qt.locale(), 'f', 0)
        title: stats.visual ? qsTr("Near-Duplicates") : qsTr("Extra Copies")
    }
    Global.Stat {
        visible: !stats.visual
        symbol: "../../assets/icons/drive-up.svg"
        accent: Theme.tertiary
        value: Qt.locale().formattedDataSize(stats.review.bytes, 2, Locale.DataSizeSIFormat)
        title: qsTr("Wasted Space")
    }
    Global.Stat {
        symbol: "../../assets/icons/scan-corners.svg"
        value: stats.review.report.scanned.toLocaleString(Qt.locale(), 'f', 0)
        title: stats.visual ? qsTr("Images Scanned") : qsTr("Scanned")
    }
    Global.Stat {
        symbol: "../../assets/icons/stopwatch.svg"
        accent: Theme.secondary
        value: qsTr("%1s").arg((stats.review.report.elapsedMs / 1000).toLocaleString(Qt.locale(), 'f', 2))
        title: qsTr("Time")
    }
    Caption {
        visible: stats.review.report.skipped > 0
        color: Theme.error
        text: qsTr("%1 skipped").arg(stats.review.report.skipped)
    }
    component Caption: Label {
        font.pixelSize: Theme.type.labelMedium
        color: Theme.surfaceVariantText
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
}
