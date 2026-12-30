pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import "../../composables"
import "../../utils"
import "../global" as Global

Pane {
    id: card
    required property var record
    signal edit
    signal rescan
    signal remove
    signal inspect
    readonly property bool needsScan: record.pending && !record.wheel
    readonly property bool conflict: record.differences > 0
    readonly property real conflictPercent: record.files > 0 ? 100 * record.differences / record.files : 0
    readonly property color accent: conflict ? Theme.error : Theme.primary
    readonly property var units: ["B", "KB", "MB", "GB", "TB", "PB"]
    readonly property int unit: Math.min(units.length - 1, Math.floor(Math.log2(Math.max(1, record.bytes)) / 10))
    padding: 0
    hoverEnabled: true
    scale: hovered ? 0.99 : 1
    Behavior on scale {
        NumberAnimation {
            duration: 800
            easing.type: Easing.OutElastic
            easing.amplitude: 2
            easing.period: 0.45
        }
    }
    Material.elevation: 0
    background: Item {
        Rectangle {
            id: paper
            // Draw only the exposed tab so the paper cannot bleed through page fades.
            visible: lift > 0
            anchors.right: parent.right
            anchors.rightMargin: 4
            width: 104
            y: 40 - lift
            height: 16 + lift
            topRightRadius: Theme.radius(16)
            color: Theme.folderPaper
            readonly property bool active: card.hovered
            property real start: 0
            property real end: 0
            property real progress: 1
            // Ease the extra lift in after the first bounce so the paper stays inside the tab.
            readonly property real settle: Math.min(1, Math.max(0, (progress - 0.15) / 0.3))
            readonly property real elastic: 1 + (Utils.easeOutElastic(progress) - 1) * Math.pow(2, -1.5 * progress)
            readonly property real eased: (25 * elastic + 9 * settle * settle * (3 - 2 * settle)) / 34
            readonly property real lift: start + (end - start) * (end > 0 ? eased : elastic)
            onActiveChanged: {
                const current = lift;
                slide.stop();
                start = active ? Math.max(0, current) : current;
                end = active ? 34 : 0;
                slide.start();
            }
            NumberAnimation {
                id: slide
                target: paper
                property: "progress"
                from: 0
                to: 1
                duration: 1200
            }
        }
        // A single contour keeps the folder tab and body seamless on translucent surfaces.
        Shape {
            id: silhouette
            anchors.fill: parent
            // Rounder would uncover the bottom of the paper.
            readonly property int corner: Math.min(28, Theme.radius(20))
            property real glow: card.hovered ? 0.65 : 0
            Behavior on glow {
                NumberAnimation {
                    duration: 400
                    easing.type: Easing.OutCubic
                }
            }
            layer.enabled: glow > 0
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: card.accent
                shadowOpacity: silhouette.glow
                shadowBlur: 1
                blurMax: 32
                // Extend the effect texture beyond the blur kernel and downward offset.
                paddingRect: Qt.rect(16, 16, 16, 16 + shadowVerticalOffset)
                shadowScale: 0.9
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 8
            }
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: Theme.cardBorderWidth || -1
                strokeColor: Theme.cardBorder
                fillColor: Qt.tint(Theme.surfaceContainer, Utils.alpha(card.accent, card.hovered ? 0.10 : 0.035))
                Behavior on fillColor {
                    ColorAnimation {
                        duration: 400
                        easing.type: Easing.OutCubic
                    }
                }
                startX: 0
                startY: silhouette.corner
                PathQuad {
                    x: silhouette.corner
                    y: 0
                    controlX: 0
                    controlY: 0
                }
                PathLine {
                    x: silhouette.width - 108
                    y: 0
                }
                PathCubic {
                    x: silhouette.width - 60
                    y: 40
                    control1X: silhouette.width - 76
                    control1Y: 0
                    control2X: silhouette.width - 92
                    control2Y: 40
                }
                PathLine {
                    x: silhouette.width - silhouette.corner
                    y: 40
                }
                PathQuad {
                    x: silhouette.width
                    y: 40 + silhouette.corner
                    controlX: silhouette.width
                    controlY: 40
                }
                PathLine {
                    x: silhouette.width
                    y: silhouette.height - silhouette.corner
                }
                PathQuad {
                    x: silhouette.width - silhouette.corner
                    y: silhouette.height
                    controlX: silhouette.width
                    controlY: silhouette.height
                }
                PathLine {
                    x: silhouette.corner
                    y: silhouette.height
                }
                PathQuad {
                    x: 0
                    y: silhouette.height - silhouette.corner
                    controlX: 0
                    controlY: silhouette.height
                }
                PathLine {
                    x: 0
                    y: silhouette.corner
                }
            }
        }
    }
    RowLayout {
        anchors.left: parent.left
        anchors.leftMargin: 16
        width: card.width - 116
        height: 40
        spacing: 8
        Rectangle {
            implicitWidth: 12
            implicitHeight: 12
            radius: 4
            color: card.accent
        }
        Label {
            Layout.fillWidth: true
            text: card.record.name
            textFormat: Text.PlainText
            color: Theme.cardTitle
            font.pixelSize: Theme.type.labelLarge
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            HoverHandler {
                id: nameHover
            }
            Global.HoverTip {
                visible: nameHover.hovered
                text: card.record.name
            }
        }
    }
    Global.ActionToolButton {
        anchors.right: parent.right
        anchors.rightMargin: 4
        width: 40
        height: 40
        icon.source: "../../assets/icons/ellipsis-horizontal.svg"
        icon.color: paper.y < height / 2 ? Theme.presetGlyph(Theme.folderPaper) : Theme.surfaceText
        text: qsTr("Binding options")
        Global.HoverTip {}
        onClicked: menu.popup()
        Global.Menu {
            id: menu
            Global.MenuItem {
                text: qsTr("Edit binding")
                icon.source: "../../assets/icons/pencil.svg"
                onTriggered: card.edit()
            }
            Global.MenuItem {
                text: qsTr("Compare again")
                icon.source: "../../assets/icons/sync-rounded.svg"
                onTriggered: card.rescan()
            }
            Global.MenuItem {
                text: qsTr("Remove binding")
                icon.source: "../../assets/icons/trash.svg"
                destructive: true
                onTriggered: card.remove()
            }
        }
    }
    component Badge: Label {
        id: badge
        property color tint: Theme.surfaceVariantText
        leftPadding: 8
        rightPadding: 8
        topPadding: 4
        bottomPadding: 4
        font.pixelSize: Theme.type.labelMedium
        color: tint
        background: Rectangle {
            radius: Theme.pill(height)
            color: Utils.alpha(badge.tint, 0.12)
        }
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        anchors.topMargin: 52
        spacing: 8
        RowLayout {
            spacing: 12
            Impl.ColorImage {
                source: card.record.type === "Volume" ? "../../assets/icons/hard-drive.svg" : card.record.type === "Mix" ? "../../assets/icons/shuffle-variant.svg" : "../../assets/icons/folder.svg"
                sourceSize: Qt.size(32, 32)
                color: card.accent
            }
            Label {
                text: card.conflict || card.record.pending ? qsTr("N/A") : (card.record.bytes / Math.pow(1024, card.unit)).toLocaleString(Qt.locale(), 'f', card.unit ? 2 : 0)
                font.pixelSize: Theme.type.headlineMedium
                font.weight: Font.DemiBold
            }
            Label {
                visible: !card.conflict && !card.record.pending
                text: card.units[card.unit]
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.type.labelLarge
            }
        }
        Flow {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 4
            Badge {
                text: qsTr("Type: %1").arg(card.record.type)
            }
            Badge {
                text: qsTr("Files: %1").arg(card.record.pending ? "-" : Utils.compactCount(card.record.files))
            }
            Badge {
                leftPadding: 28
                text: qsTr("Linked: %1").arg(card.record.paths.length)
                Impl.ColorImage {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    source: "../../assets/icons/link.svg"
                    sourceSize: Qt.size(16, 16)
                    color: parent.color
                }
                HoverHandler {
                    id: linkedHover
                }
                Global.HoverTip {
                    visible: linkedHover.hovered
                    text: card.record.paths.map(path => Neat.displayPath(path)).join("\n")
                    width: Math.min(implicitWidth, 400)
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 8
            spacing: 4
            Label {
                Layout.fillWidth: true
                text: card.record.pending ? qsTr("Pending") : card.conflict ? qsTr("Conflict") : qsTr("Virtual Bind")
                font.pixelSize: Theme.type.labelLarge
                font.weight: Font.DemiBold
                color: card.accent
            }
            Badge {
                tint: card.accent
                text: card.conflict ? qsTr("%1%").arg(Number(card.conflictPercent.toFixed(2))) : card.record.pending ? qsTr("Not scanned") : card.record.quick ? qsTr("Ready") : qsTr("Virtual binding")
            }
        }
        Global.Button {
            id: open
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            topInset: 0
            bottomInset: 0
            verticalPadding: 0
            text: card.needsScan ? qsTr("Scan folders") : card.conflict ? qsTr("Review conflict") : qsTr("Open folder")
            icon.source: card.conflict ? "../../assets/icons/warning.svg" : "../../assets/icons/folder.svg"
            icon.width: 20
            icon.height: 20
            icon.color: Material.foreground
            Material.background: card.conflict ? card.accent : Theme.primaryFill
            Material.foreground: card.conflict ? Theme.presetGlyph(card.accent) : Theme.primaryText
            Material.elevation: 0
            Global.PressFeedback {
                control: open
                pressedScale: 0.94
            }
            onClicked: card.needsScan ? card.rescan() : card.inspect()
        }
    }
}
