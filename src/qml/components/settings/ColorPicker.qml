pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

import QtQuick.Layouts
import fartools
import "../../composables"
import "../../utils/Palettes.js" as Palettes
import "../global" as Global

Global.Dialog {
    id: picker
    property string token
    property string picked: "#000000" // exact #rrggbb, not a rounded trip through HSV
    // Kept apart from `picked`: greys and black have no hue of their own.
    property real hue: 0
    property real saturation: 0
    property real brightness: 0
    signal chosen(string name, string hex)

    readonly property var recents: Theme.settings.recent.split(" ").filter(c => /^#[0-9a-f]{6}$/.test(c))
    readonly property var themeColors: Array.from(new Set(Object.values(Theme.customTokens).map(c => c.toLowerCase())))

    function edit(name: string, hex: string) {
        token = name;
        hue = 0;
        take(hex);
        source.currentIndex = recents.length ? 0 : 1;
        sync();
        open();
        valueField.forceActiveFocus();
        valueField.selectAll();
    }
    function sync() {
        valueField.text = Palettes.formatColor(picked, format.currentIndex);
    }
    function take(hex: string) {
        const c = Qt.color(hex);
        if (c.hsvHue >= 0)
            hue = c.hsvHue;
        saturation = c.hsvSaturation;
        brightness = c.hsvValue;
        picked = hex.toLowerCase();
    }
    function mixed(h: real, s: real, v: real) {
        hue = h;
        saturation = Math.max(0, Math.min(1, s));
        brightness = Math.max(0, Math.min(1, v));
        picked = Qt.hsva(hue, saturation, brightness, 1).toString();
        sync();
    }

    // "on_primary_container" reads as "Edit On Primary Container Color".
    title: qsTr("Edit %1 Color").arg(token.split("_").map(w => w.charAt(0).toUpperCase() + w.slice(1)).join(" "))
    width: Math.min(360, parent.width - 32)
    height: Math.min(implicitHeight, parent.height - 32)
    padding: 24
    topPadding: 16
    bottomPadding: 8
    Material.accent: Theme.primary
    onAccepted: {
        Theme.settings.recent = [picked].concat(recents.filter(c => c !== picked)).slice(0, 16).join(" ");
        chosen(token, picked);
    }
    background: Rectangle {
        radius: Theme.radius(28)
        color: Theme.surfaceContainer
        border.width: 1
        border.color: Theme.outlineVariant
    }

    ScreenPicker {
        id: eyedropper
        onPicked: hex => {
            picker.hue = 0;
            picker.take(hex);
            picker.sync();
        }
    }

    component Outline: Rectangle {
        property Item control
        radius: Theme.pill(height)
        color: "transparent"
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? Theme.primary : Theme.outlineVariant
    }
    component Choice: Global.ComboBox {
        id: choice
        Layout.preferredHeight: 40
        font.weight: Font.Medium
        background: Outline {
            control: choice
            color: Qt.alpha(Theme.surfaceText, choice.hovered ? 0.06 : 0)
        }
    }

    component Knob: Rectangle {
        property bool lifted: false
        width: 20
        height: 20
        radius: 10
        border.width: 3
        border.color: "#ffffff"
        scale: lifted ? 1.2 : 1
        Behavior on scale {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }
        // Keeps the white ring visible on light colors.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.4)
        }
    }

    contentItem: ColumnLayout {
        spacing: 16

        Rectangle {
            id: area
            Layout.fillWidth: true
            Layout.preferredHeight: 192
            Layout.minimumHeight: 80
            radius: Theme.radius(24)
            color: Qt.hsva(picker.hue, 1, 1, 1)
            activeFocusOnTab: true
            Accessible.role: Accessible.Slider
            Accessible.focusable: true
            Accessible.name: qsTr("Saturation and brightness")
            Accessible.description: qsTr("Arrow keys adjust the color")
            function nudge(s: real, v: real) {
                picker.mixed(picker.hue, picker.saturation + s, picker.brightness + v);
            }
            Keys.onLeftPressed: nudge(-0.02, 0)
            Keys.onRightPressed: nudge(0.02, 0)
            Keys.onUpPressed: nudge(0, 0.02)
            Keys.onDownPressed: nudge(0, -0.02)

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0
                        color: "#ffffff"
                    }
                    GradientStop {
                        position: 1
                        color: Qt.rgba(1, 1, 1, 0)
                    }
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: Qt.rgba(0, 0, 0, 0)
                    }
                    GradientStop {
                        position: 1
                        color: "#000000"
                    }
                }
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: -4
                radius: parent.radius + 4
                color: "transparent"
                border.width: 2
                border.color: Theme.primary
                visible: area.activeFocus
            }
            MouseArea {
                id: drag
                anchors.fill: parent
                preventStealing: true
                cursorShape: Qt.CrossCursor
                function pick(x: real, y: real) {
                    picker.mixed(picker.hue, x / width, 1 - y / height);
                }
                onPressed: mouse => {
                    area.forceActiveFocus(Qt.MouseFocusReason);
                    pick(mouse.x, mouse.y);
                }
                onPositionChanged: mouse => pick(mouse.x, mouse.y)
            }
            Knob {
                x: picker.saturation * area.width - width / 2
                y: (1 - picker.brightness) * area.height - height / 2
                color: picker.picked
                lifted: drag.pressed
            }
        }

        RowLayout {
            spacing: 12
            Global.ActionToolButton {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                visible: Matugen.canPickColor()
                text: qsTr("Pick a color from the screen")
                icon.source: "../../assets/icons/pipette.svg"
                icon.width: 24
                icon.height: 24
                icon.color: Theme.surfaceVariantText
                Global.HoverTip {}
                onClicked: eyedropper.start()
            }
            Global.Slider {
                id: hueSlider
                Layout.fillWidth: true
                value: picker.hue
                Accessible.name: qsTr("Hue")
                onMoved: picker.mixed(value, picker.saturation, picker.brightness)
                background: Rectangle {
                    y: (hueSlider.height - height) / 2
                    width: hueSlider.width
                    height: 12
                    radius: 6
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop {
                            position: 0
                            color: "#ff0000"
                        }
                        GradientStop {
                            position: 1 / 6
                            color: "#ffff00"
                        }
                        GradientStop {
                            position: 2 / 6
                            color: "#00ff00"
                        }
                        GradientStop {
                            position: 3 / 6
                            color: "#00ffff"
                        }
                        GradientStop {
                            position: 4 / 6
                            color: "#0000ff"
                        }
                        GradientStop {
                            position: 5 / 6
                            color: "#ff00ff"
                        }
                        GradientStop {
                            position: 1
                            color: "#ff0000"
                        }
                    }
                }
                handle: Knob {
                    x: hueSlider.visualPosition * (hueSlider.width - width)
                    y: (hueSlider.height - height) / 2
                    color: Qt.hsva(picker.hue, 1, 1, 1)
                    lifted: hueSlider.pressed || hueSlider.visualFocus
                }
            }
        }

        RowLayout {
            spacing: 12
            Choice {
                id: format
                Layout.preferredWidth: 112
                model: ["Hex", "RGB", "HSL"]
                Accessible.name: qsTr("Color format")
                onActivated: picker.sync()
            }
            Global.CompactField {
                id: valueField
                Layout.fillWidth: true
                fillColor: Theme.surfaceContainer
                horizontalAlignment: Text.AlignHCenter
                font.weight: Font.Medium
                hint: format.currentText
                maximumLength: 18
                readonly property bool valid: Palettes.parseColor(text, format.currentIndex) !== ""
                // `valid` has not updated yet when this fires.
                onTextEdited: {
                    const hex = Palettes.parseColor(text, format.currentIndex);
                    if (hex)
                        picker.take(hex);
                }
                onAccepted: if (valid)
                    picker.accept()
                onActiveFocusChanged: if (!activeFocus)
                    picker.sync()
                Outline {
                    anchors.fill: parent
                    control: valueField
                }
            }
        }

        Choice {
            id: source
            Layout.fillWidth: true
            model: [qsTr("Last Colors"), qsTr("Theme Colors")]
            Accessible.name: qsTr("Color swatches")
        }

        // Two rows of eight; longer lists scroll.
        GridView {
            id: swatches
            Layout.fillWidth: true
            Layout.preferredHeight: 72
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: width / 8
            cellHeight: 36
            model: source.currentIndex === 0 ? picker.recents : picker.themeColors
            ScrollBar.vertical: Global.ScrollThumb {}
            delegate: AbstractButton {
                id: swatch
                required property string modelData
                width: swatches.cellWidth
                height: swatches.cellHeight
                text: modelData.toUpperCase()
                hoverEnabled: true
                Accessible.name: text
                Global.PressFeedback {
                    control: swatch
                    pressedScale: 0.85
                }
                Global.HoverTip {
                    text: swatch.text
                }
                contentItem: Item {
                    Rectangle {
                        anchors.centerIn: parent
                        width: 24
                        height: 24
                        radius: Theme.radius(6)
                        color: swatch.modelData
                        border.width: swatch.visualFocus || picker.picked === swatch.modelData ? 2 : 1
                        border.color: swatch.visualFocus || picker.picked === swatch.modelData ? Theme.surfaceText : Qt.tint(color, Qt.alpha(Theme.surfaceText, 0.2))
                    }
                }
                onClicked: {
                    picker.hue = 0;
                    picker.take(modelData);
                    picker.sync();
                }
            }
            Label {
                anchors.centerIn: parent
                visible: !swatches.count
                text: qsTr("Colors you apply show up here")
                font.pixelSize: Theme.type.bodySmall
                color: Theme.surfaceVariantText
            }
        }
    }

    footer: RowLayout {
        spacing: 8
        Item {
            Layout.fillWidth: true
        }
        Global.Button {
            Layout.topMargin: 16
            Layout.bottomMargin: 16
            Layout.preferredHeight: 40
            topInset: 0
            bottomInset: 0
            text: qsTr("Cancel")
            flat: true
            onClicked: picker.reject()
        }
        Global.Button {
            Layout.rightMargin: 24
            Layout.preferredHeight: 40
            topInset: 0
            bottomInset: 0
            verticalPadding: 0
            spacing: 8
            text: qsTr("Apply")
            icon.source: "../../assets/icons/check.svg"
            icon.width: 24
            icon.height: 24
            enabled: valueField.valid
            icon.color: enabled ? Theme.primaryText : Theme.disabledText
            Material.background: enabled ? Theme.primaryFill : Theme.disabledContainer
            Material.foreground: enabled ? Theme.primaryText : Theme.disabledText
            Material.elevation: 0
            onClicked: picker.accept()
        }
    }
}
