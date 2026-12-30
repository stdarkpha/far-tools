pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Controls.impl as Impl
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import fartools
import "../utils/Formats.js" as Formats
import "../components/global" as Global
import "../components/swap" as Converter
import "../composables"

Pane {
    id: page
    property bool expanded: true
    leftPadding: expanded ? 4 : 16
    Behavior on leftPadding {
        NumberAnimation {
            duration: 400
        }
    }
    rightPadding: 16
    topPadding: 0
    bottomPadding: 16
    Material.background: "transparent"

    readonly property var categories: [
        {
            title: qsTr("Image Converter"),
            icon: "image",
            tint: Theme.documentPreset,
            pairs: Formats.pairs.image
        },
        {
            title: qsTr("Video Converter"),
            icon: "video",
            tint: Theme.videoPreset,
            pairs: Formats.pairs.video
        },
        {
            title: qsTr("Audio Converter"),
            icon: "music",
            tint: Qt.darker(Theme.chartColors[5], 1.5),
            pairs: Formats.pairs.audio
        },
        {
            title: qsTr("PDF Converter"),
            icon: "file-text",
            tint: Theme.audioPreset,
            pairs: Formats.pairs.pdf
        },
        {
            title: qsTr("Document Converter"),
            icon: "book-open",
            tint: Theme.chartColors[4],
            pairs: Formats.pairs.document
        },
        {
            title: qsTr("Data Converter"),
            icon: "database",
            tint: Theme.chartColors[1],
            pairs: Formats.pairs.data
        },
        {
            title: qsTr("Archive Converter"),
            icon: "archive",
            tint: Theme.picturePreset,
            pairs: Formats.pairs.archive
        },
        {
            title: qsTr("Font Converter"),
            icon: "type",
            tint: Theme.chartColors[3],
            pairs: Formats.pairs.font
        }
    ]
    property int selected: 0
    Component.onDestruction: cache.save()
    Global.PageState {
        id: cache
        key: "swap"
        capture: () => ({
                    selected: page.selected
                })
        apply: saved => {
            if (page.categories[saved?.selected])
                page.selected = saved.selected;
        }
    }
    readonly property var category: categories[selected]

    Dialogs.FileDialog {
        id: picker
        property string pair: ""
        title: qsTr("Convert %1").arg(pair.replace(':', ' → '))
        onAccepted: Swap.convert(selectedFile, pair)
    }
    Global.Dialog {
        id: options
        title: page.category.title
        width: Math.min(480, page.width)
        standardButtons: Dialog.Cancel
        contentItem: ColumnLayout {
            spacing: 12
            Note {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: qsTr("Choose a conversion, then select a file. New files are saved beside the original.")
            }
            GridLayout {
                columns: 2
                columnSpacing: 8
                rowSpacing: 4
                Repeater {
                    model: page.category.pairs
                    Global.Button {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        text: modelData.replace(':', ' → ')
                        Material.roundedScale: Theme.radius(Material.MediumScale)
                        onClicked: {
                            const ext = modelData.split(':')[0].toLowerCase();
                            const patterns = ext === 'jpg' ? '*.jpg *.jpeg *.JPG *.JPEG' : '*.' + ext + ' *.' + ext.toUpperCase();
                            picker.pair = modelData;
                            picker.nameFilters = [ext.toUpperCase() + ' (' + patterns + ')'];
                            options.close();
                            picker.open();
                        }
                    }
                }
            }
        }
    }
    component Note: Label {
        color: Theme.surfaceVariantText
        font.pixelSize: Theme.type.labelMedium
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    component Heading: Note {
        color: Theme.surfaceText
        font.pixelSize: Theme.type.titleMedium
        font.weight: Font.DemiBold
    }
    component Action: Global.ActionToolButton {
        required property string glyph
        icon.source: "../assets/icons/" + glyph + ".svg"
        icon.width: 20
        icon.height: 20
        Global.HoverTip {}
    }
    component Badge: Rectangle {
        required property var category
        implicitWidth: 36
        implicitHeight: 36
        color: category.tint
        radius: Theme.radius(12)
        Impl.ColorImage {
            anchors.centerIn: parent
            source: "../assets/icons/" + parent.category.icon + ".svg"
            sourceSize: Qt.size(20, 20)
            color: Theme.presetGlyph(parent.color)
        }
    }
    // The glass and its blur mask must follow exactly the same moving outline.
    component Flap: Shape {
        id: face
        required property real lift
        property color tint: Theme.surfaceContainer
        property color edge: "transparent"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 1.5
            strokeColor: face.edge
            fillColor: face.tint
            PathSvg {
                readonly property real right: face.width - 1
                readonly property real bottom: face.height - 1
                readonly property int r: Theme.radius(20)
                readonly property int s: Theme.radius(16)
                path: `M1 ${33 + r - face.lift} q0 ${-r} ${r} ${-r} H56 c32 0 16 47 48 47 H${right - s} q${s} 0 ${s} ${s} V${bottom - r} q0 ${r} ${-r} ${r} H${1 + r} q${-r} 0 ${-r} ${-r} Z`
            }
        }
    }
    component Tile: Global.Button {
        id: tile
        required property var category
        padding: 16
        topInset: 0
        bottomInset: 0
        background: Rectangle {
            radius: Theme.radius(16)
            color: Qt.tint(Theme.panel, Qt.alpha(Theme.surfaceText, tile.down ? 0.12 : tile.hovered ? 0.08 : 0))
            border.color: tile.visualFocus ? Theme.primary : Qt.alpha(Theme.outlineVariant, 0.6)
            Behavior on color {
                ColorAnimation {
                    duration: 400
                }
            }
        }
        Global.PressFeedback {
            control: tile
            pressedScale: 0.98
        }
    }

    Flickable {
        enabled: !wheel.showing
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: body.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: Global.ScrollThumb {}
        ColumnLayout {
            id: body
            width: parent.width - 12
            spacing: 12
            RowLayout {
                Layout.minimumHeight: 40
                Heading {
                    Layout.fillWidth: true
                    text: qsTr("Recent conversions")
                }
                Action {
                    visible: recent.count > 0
                    glyph: "trash"
                    text: qsTr("Clear history without deleting files")
                    enabled: Swap.history.length > 0
                    onClicked: Swap.save([])
                }
                Action {
                    visible: recent.count > 0
                    glyph: "arrow-left"
                    text: qsTr("Previous conversion")
                    enabled: !recent.atXBeginning && recent.count > 0
                    onClicked: recent.slide(-1)
                }
                Action {
                    visible: recent.count > 0
                    glyph: "arrow-right"
                    text: qsTr("Next conversion")
                    enabled: !recent.atXEnd && recent.count > 0
                    onClicked: recent.slide(1)
                }
            }
            ListView {
                id: recent
                Layout.fillWidth: true
                Layout.preferredHeight: 124
                orientation: ListView.Horizontal
                spacing: 12
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                snapMode: ListView.SnapToItem
                model: Swap.history
                readonly property real cardWidth: width >= 696 ? Math.min(320, (width - 24) / 3) : Math.min(256, width)
                function slide(direction) {
                    cancelFlick();
                    const stride = cardWidth + spacing;
                    const next = (Math.round((contentX - originX) / stride) + direction) * stride;
                    scroll.to = originX + Math.max(0, Math.min(contentWidth - width, next));
                    scroll.restart();
                }
                NumberAnimation {
                    id: scroll
                    target: recent
                    property: "contentX"
                    duration: 400
                    easing.type: Easing.OutCubic
                }
                onDraggingChanged: if (dragging)
                    scroll.stop()
                onModelChanged: {
                    scroll.stop();
                    positionViewAtBeginning();
                }
                ScrollBar.horizontal: Global.ScrollThumb {}
                Rectangle {
                    anchors.fill: parent
                    visible: !recent.count
                    radius: Theme.radius(16)
                    border.color: Qt.alpha(Theme.outlineVariant, 0.48)
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop {
                            position: 0
                            color: Theme.panel
                        }
                        GradientStop {
                            position: 0.36
                            color: Qt.tint(Theme.panel, Qt.alpha(Theme.documentPreset, 0.10))
                        }
                        GradientStop {
                            position: 0.72
                            color: Qt.tint(Theme.panel, Qt.alpha(Theme.videoPreset, 0.07))
                        }
                        GradientStop {
                            position: 1
                            color: Theme.panel
                        }
                    }
                    RowLayout {
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 32, implicitWidth)
                        spacing: 24
                        Item {
                            visible: recent.width >= 400
                            implicitWidth: 112
                            implicitHeight: 80
                            Global.FileIcon {
                                x: 0
                                y: 4
                                width: 56
                                height: 56
                                rotation: -14
                                color: Theme.documentPreset
                                ext: "png"
                            }
                            Global.FileIcon {
                                x: 56
                                y: 4
                                width: 56
                                height: 56
                                rotation: 14
                                color: Theme.audioPreset
                                ext: "pdf"
                            }
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                width: 36
                                height: 36
                                radius: 18
                                color: Theme.surfaceContainerHigh
                                border.color: Theme.outlineVariant
                                Impl.ColorImage {
                                    anchors.centerIn: parent
                                    source: "../assets/icons/swap.svg"
                                    sourceSize: Qt.size(24, 24)
                                    color: Theme.surfaceText
                                }
                            }
                        }
                        ColumnLayout {
                            spacing: 4
                            Heading {
                                Layout.fillWidth: true
                                text: qsTr("No conversions yet")
                            }
                            Note {
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                color: Qt.alpha(Theme.surfaceVariantText, 0.78)
                                text: qsTr("Choose a converter below or drag a file here.\nDrop it on a format to start converting.")
                            }
                        }
                    }
                }
                delegate: Tile {
                    id: result
                    required property var modelData
                    width: recent.cardWidth
                    height: recent.height
                    category: page.categories.find(c => c.pairs.includes(modelData.pair)) ?? page.categories[0]
                    text: qsTr("Show in folder: %1").arg(Neat.displayPath(modelData.url))
                    onClicked: FileTools.reveal(modelData.url)
                    Global.HoverTip {}
                    // Feather the category colour into the top edge of the history card.
                    Canvas {
                        anchors.fill: parent
                        anchors.margins: 4
                        property color tint: result.category.tint
                        onTintChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext('2d');
                            ctx.reset();
                            const x = width * 0.72;
                            const r = Math.min(width * 0.28, height);
                            const glow = ctx.createRadialGradient(x, 0, 0, x, 0, r);
                            glow.addColorStop(0, Qt.alpha(tint, 0.26));
                            glow.addColorStop(1, Qt.alpha(tint, 0));
                            ctx.fillStyle = glow;
                            ctx.fillRect(0, 0, width, height);
                        }
                    }
                    contentItem: ColumnLayout {
                        spacing: 4
                        RowLayout {
                            Badge {
                                category: result.category
                            }
                            Item {
                                Layout.fillWidth: true
                            }
                            Note {
                                text: result.modelData.pair.replace(':', ' → ')
                            }
                        }
                        Heading {
                            Layout.fillWidth: true
                            text: Neat.displayPath(result.modelData.url).split('/').pop()
                            elide: Text.ElideMiddle
                        }
                        Note {
                            text: Qt.formatDateTime(new Date(result.modelData.time), 'dd MMM yyyy  ·  hh:mm')
                        }
                    }
                }
            }
            RowLayout {
                visible: Swap.busy || !!Swap.error
                BusyIndicator {
                    running: Swap.busy
                    visible: running
                    implicitWidth: 32
                    implicitHeight: 32
                }
                Note {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    color: Swap.busy ? Theme.primary : Theme.error
                    text: Swap.busy ? qsTr("Converting %1…").arg(Swap.pending.replace(':', ' → ')) : Swap.error
                }
            }
            Heading {
                Layout.topMargin: 8
                text: qsTr("Converters")
            }
            GridLayout {
                id: folders
                Layout.fillWidth: true
                Layout.maximumWidth: columns * cardWidth + (columns - 1) * columnSpacing
                Layout.alignment: Qt.AlignLeft
                columns: Math.max(1, Math.min(page.categories.length, Math.floor((body.width + columnSpacing) / (216 + columnSpacing))))
                readonly property int cardWidth: Math.min(280, Math.floor((body.width - (columns - 1) * columnSpacing) / columns))
                rowSpacing: 20
                columnSpacing: 20
                Repeater {
                    model: page.categories
                    Tile {
                        id: card
                        required property int index
                        required property var modelData
                        category: modelData
                        Layout.preferredWidth: folders.cardWidth
                        Layout.preferredHeight: Math.round(folders.cardWidth * 0.75)
                        padding: 0
                        leftPadding: 0
                        rightPadding: 0
                        verticalPadding: 0
                        enabled: !!category.pairs.length && !Swap.busy
                        text: category.title
                        function chooseConversion() {
                            page.selected = index;
                            options.open();
                        }
                        onClicked: chooseConversion()
                        HoverHandler {
                            id: pointer
                            blocking: false
                        }
                        Global.HoverTip {
                            text: Array.from(new Set(card.category.pairs.join(':').split(':'))).join('  ·  ')
                        }
                        property real phase: 0
                        NumberAnimation on phase {
                            from: 0
                            to: 1
                            duration: 2800
                            loops: Animation.Infinite
                            running: card.visible
                            paused: !card.enabled || !pointer.hovered
                        }
                        readonly property bool active: enabled && (pointer.hovered || visualFocus || convertButton.visualFocus)
                        property real hoverScale: active ? 0.98 : 1
                        Behavior on hoverScale {
                            NumberAnimation {
                                duration: 600
                                easing.type: Easing.OutElastic
                                easing.amplitude: 1.1
                                easing.period: 0.5
                            }
                        }
                        // Scale both visual layers around the same center without shrinking the hit area.
                        readonly property Scale zoom: Scale {
                            origin.x: card.width / 2
                            origin.y: card.height / 2
                            xScale: card.hoverScale
                            yScale: card.hoverScale
                        }
                        property real lift: active ? 32 : 0
                        Behavior on lift {
                            NumberAnimation {
                                duration: 400
                                easing.type: Easing.InOutCubic
                            }
                        }
                        background: Item {
                            transform: card.zoom
                            Item {
                                id: backing
                                anchors.fill: parent
                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.radius(24)
                                    color: Theme.dark ? Theme.surfaceContainerHigh : Theme.surfaceContainerLow
                                }
                                Shape {
                                    id: insert
                                    readonly property color base: card.category.tint
                                    readonly property real span: width * 1.2
                                    readonly property color shadow: Qt.hsla((base.hslHue + 0.985) % 1, base.hslSaturation, base.hslLightness - 0.09, 1)
                                    readonly property color accent: Qt.hsla((base.hslHue + 0.015) % 1, base.hslSaturation, base.hslLightness + 0.13, 1)
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    preferredRendererType: Shape.CurveRenderer
                                    ShapePath {
                                        strokeWidth: -1
                                        fillGradient: LinearGradient {
                                            x1: insert.span * (2 * card.phase - 0.08)
                                            x2: x1 + insert.span
                                            y1: 0
                                            y2: 0
                                            spread: ShapeGradient.ReflectSpread
                                            GradientStop {
                                                position: 0
                                                color: insert.shadow
                                            }
                                            GradientStop {
                                                position: 0.5
                                                color: insert.base
                                            }
                                            GradientStop {
                                                position: 1
                                                color: insert.accent
                                            }
                                        }
                                        PathSvg {
                                            readonly property int r: Theme.radius(16)
                                            path: `M${r} 0 H${insert.width - r} q${r} 0 ${r} ${r} V${insert.height - r} q0 ${r} ${-r} ${r} H${r} q${-r} 0 ${-r} ${-r} V${r} q0 ${-r} ${r} ${-r} Z`
                                        }
                                    }
                                }
                            }
                            Flap {
                                id: mask
                                lift: card.lift
                                visible: false
                                layer.enabled: true
                            }
                            MultiEffect {
                                anchors.fill: parent
                                source: backing
                                blurEnabled: true
                                blurMax: 64
                                blurMultiplier: 0.35
                                blur: 1
                                autoPaddingEnabled: false
                                maskEnabled: true
                                maskSource: mask
                            }
                            Flap {
                                lift: card.lift
                                tint: Qt.alpha(Theme.dark ? Theme.surfaceContainer : Theme.surfaceContainerHigh, 0.80)
                                edge: card.active ? card.category.tint : Theme.outlineVariant
                                Behavior on edge {
                                    ColorAnimation {
                                        duration: 400
                                    }
                                }
                                layer.enabled: card.lift > 0 && GraphicsInfo.api !== GraphicsInfo.Software
                                layer.effect: MultiEffect {
                                    shadowEnabled: true
                                    shadowColor: card.category.tint
                                    shadowOpacity: 0.7 * card.lift / 32
                                    shadowBlur: 1
                                    blurMax: 20
                                    shadowHorizontalOffset: 0
                                    shadowVerticalOffset: 0
                                    paddingRect: Qt.rect(12, 12, 12, 12)
                                }
                            }
                        }
                        contentItem: Item {
                            transform: card.zoom
                            Global.Button {
                                id: convertButton
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: 16
                                anchors.rightMargin: 16
                                anchors.bottomMargin: 16
                                height: 32
                                topInset: 0
                                bottomInset: 0
                                verticalPadding: 0
                                text: qsTr("Convert now")
                                Material.foreground: Theme.dark ? Theme.presetGlyph(card.category.tint) : Theme.folderGlyph
                                background: Rectangle {
                                    radius: Theme.pill(height)
                                    color: Qt.tint(card.category.tint, Qt.alpha(convertButton.Material.foreground, convertButton.down ? 0.12 : convertButton.hovered || convertButton.visualFocus ? 0.08 : 0))
                                    Behavior on color {
                                        ColorAnimation {
                                            duration: 400
                                        }
                                    }
                                }
                                opacity: Math.max(0, card.lift / 16 - 1)
                                visible: opacity > 0
                                enabled: card.active
                                onClicked: card.chooseConversion()
                            }
                            Badge {
                                x: 16
                                y: 48 - card.lift
                                width: 40
                                height: 40
                                category: card.category
                            }
                            ColumnLayout {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 16
                                anchors.bottomMargin: 16 + card.lift * 1.25
                                spacing: 4
                                Heading {
                                    Layout.fillWidth: true
                                    text: card.text
                                }
                                Note {
                                    text: card.category.pairs.length ? qsTr("%1 available").arg(card.category.pairs.length) : qsTr("Coming soon")
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    Converter.ConversionWheel {
        id: wheel
        anchors.fill: parent
        categories: page.categories
    }
}
