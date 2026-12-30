pragma ComponentBehavior: Bound
import QtQuick

import QtQuick.Controls
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import fartools
import "../../composables"
import "../../utils/Palettes.js" as Palettes
import "../global" as Global

// Everything here writes straight to Theme, which persists it.
ColumnLayout {
    id: tab
    readonly property bool linux: Qt.platform.os === "linux"
    readonly property bool windows: Qt.platform.os === "windows"
    readonly property string mode: Theme.settings.mode || (linux && Theme.fromDesktop ? "system" : "default")
    property string importError

    spacing: 0

    // Every role has a swatch, even when an imported file leaves some out.
    readonly property var editorTokens: Object.assign({}, Theme.dark ? Theme.darkTokens : Theme.lightTokens, Theme.customTokens)
    function setColor(name: string, hex: string) {
        Theme.settings.imported = JSON.stringify(Object.assign({}, editorTokens, {
            [name]: hex
        }));
        Theme.settings.preset = "imported";
    }
    function exportTheme(url: string) {
        const error = Matugen.writeTheme(url, JSON.stringify(editorTokens, null, 2) + "\n");
        importError = error ? qsTr("Could not save the theme: %1").arg(error) : "";
    }
    ColorPicker {
        id: colorPicker
        onChosen: (name, hex) => tab.setColor(name, hex)
    }
    Dialogs.FileDialog {
        id: saver
        title: qsTr("Export current theme")
        fileMode: Dialogs.FileDialog.SaveFile
        defaultSuffix: "json"
        nameFilters: [qsTr("JSON theme (*.json)")]
        onAccepted: tab.exportTheme(selectedFile.toString())
    }

    Dialogs.FileDialog {
        id: picker
        title: qsTr("Import theme file")
        nameFilters: [qsTr("JSON theme (*.json)")]
        onAccepted: tab.importTheme(selectedFile.toString())
    }
    function importTheme(url: string) {
        const text = Matugen.readTheme(url);
        const result = text ? Palettes.parseTheme(text) : {
            error: qsTr("Could not read the file (UTF-8, 64 KB at most).")
        };
        importError = result.error ?? "";
        if (importError)
            return;
        Theme.settings.imported = JSON.stringify(result.tokens);
        Theme.settings.preset = "imported";
    }

    SettingRow {
        title: qsTr("Scheme mode")
        hint: qsTr("Where the app gets its colors.")
        GridLayout {
            columns: width >= 540 ? 3 : 1
            Layout.fillWidth: true
            columnSpacing: 12
            rowSpacing: 12
            uniformCellWidths: true
            Global.ModeCard {
                animateSelection: true
                checked: tab.mode === "default"
                text: qsTr("Default")
                icon.source: "../../assets/icons/sparkles.svg"
                description: qsTr("Built-in colors: auto, light or dark.")
                onClicked: {
                    Theme.settings.mode = "default";
                    Theme.preferBuiltin = true;
                }
            }
            Global.ModeCard {
                animateSelection: true
                enabled: tab.linux
                opacity: enabled ? 1 : 0.5
                checked: tab.mode === "system"
                text: qsTr("Seamless Desktop")
                icon.source: "../../assets/icons/palette.svg"
                description: qsTr("Follows your desktop's color system. Linux only.")
                onClicked: {
                    Theme.settings.mode = "system";
                    Theme.preferBuiltin = false;
                }
            }
            Global.ModeCard {
                animateSelection: true
                checked: tab.mode === "custom"
                text: qsTr("Custom & Presets")
                icon.source: "../../assets/icons/filter.svg"
                description: qsTr("Pick a theme and tune the window.")
                onClicked: Theme.settings.mode = "custom"
            }
        }
    }

    Collapse {
        shown: tab.mode === "default"
        SettingRow {
            title: qsTr("Color mode")
            hint: qsTr("Switch between light and dark, or match your system settings automatically.")
            RowLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: 480
                spacing: 8
                uniformCellSizes: true
                ColorModeCard {
                    Layout.fillWidth: true
                    scheme: "auto"
                    text: qsTr("System")
                    checked: Theme.scheme === scheme
                    onClicked: Theme.scheme = scheme
                }
                ColorModeCard {
                    Layout.fillWidth: true
                    scheme: "light"
                    text: qsTr("Light")
                    checked: Theme.scheme === scheme
                    onClicked: Theme.scheme = scheme
                }
                ColorModeCard {
                    Layout.fillWidth: true
                    scheme: "dark"
                    text: qsTr("Dark")
                    checked: Theme.scheme === scheme
                    onClicked: Theme.scheme = scheme
                }
            }
        }
    }

    Collapse {
        shown: tab.mode === "custom"

        SettingRow {
            title: qsTr("Theme")
            hint: qsTr("Choose a preset or import your own.")
            RowLayout {
                spacing: 8
                ActionButton {
                    text: qsTr("Import theme file")
                    icon.source: "../../assets/icons/download.svg"
                    onClicked: picker.open()
                }
                ActionButton {
                    text: qsTr("Export current theme")
                    icon.source: "../../assets/icons/file-code.svg"
                    onClicked: saver.open()
                }
            }
            Label {
                Layout.fillWidth: true
                visible: tab.importError !== ""
                text: tab.importError
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                font.pixelSize: Theme.type.bodySmall
                color: Theme.error
            }
            GridLayout {
                columns: width >= 720 ? 3 : width >= 420 ? 2 : 1
                Layout.fillWidth: true
                columnSpacing: 12
                rowSpacing: 12
                uniformCellWidths: true
                Repeater {
                    model: Theme.importedTheme ? Palettes.presets.concat({
                        id: "imported",
                        name: qsTr("Custom"),
                        description: qsTr("Your edited or imported colors"),
                        tokens: Theme.importedTheme
                    }) : Palettes.presets
                    PresetCard {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        preset: modelData
                        active: Theme.settings.preset === modelData.id
                        onClicked: Theme.settings.preset = modelData.id
                    }
                }
            }
        }
        SettingRow {
            title: qsTr("Colors")
            hint: qsTr("Click a color to change it. Editing a preset replaces your Custom theme.")
            Loader {
                Layout.fillWidth: true
                active: tab.mode === "custom"
                sourceComponent: TokenInspector {
                    editable: true
                    tokens: tab.editorTokens
                    onEdit: (name, hex) => colorPicker.edit(name, hex)
                }
            }
        }
        SliderRow {
            title: qsTr("Window background")
            hint: qsTr("Opacity of the window behind the content.")
            from: 40
            to: 100
            stepSize: 5
            value: Theme.settings.opacity
            onValueChanged: Theme.settings.opacity = value
            suffix: "%"
        }
        SettingRow {
            title: qsTr("Blur")
            hint: qsTr("Default is Mica on Windows and your compositor's blur on Linux. Other choices need Hyprland or Windows 11 22H2.")
            Segmented {
                Layout.fillWidth: true
                current: Theme.settings.blur
                onCurrentChanged: Theme.settings.blur = current
                model: [
                    {
                        text: qsTr("No blur"),
                        enabled: Matugen.canBlur()
                    },
                    {
                        text: qsTr("Default")
                    },
                    {
                        text: qsTr("Acrylic"),
                        enabled: tab.windows && Matugen.canBlur()
                    },
                    {
                        text: qsTr("Mica"),
                        enabled: tab.windows && Matugen.canBlur()
                    },
                    {
                        text: qsTr("Mica Alt"),
                        enabled: tab.windows && Matugen.canBlur()
                    }
                ]
            }
        }
        SliderRow {
            title: qsTr("Roundness")
            hint: qsTr("Corner radius of surfaces, buttons and inputs.")
            from: 0
            to: 24
            stepSize: 2
            value: Theme.settings.roundness
            onValueChanged: Theme.settings.roundness = value
            suffix: " px"
        }
        SliderRow {
            title: qsTr("Border width")
            from: 0
            to: 4
            stepSize: 1
            value: Theme.settings.borderWidth
            onValueChanged: Theme.settings.borderWidth = value
            suffix: " px"
        }
        SliderRow {
            title: qsTr("Border opacity")
            from: 0
            to: 100
            stepSize: 5
            value: Theme.settings.borderOpacity
            onValueChanged: Theme.settings.borderOpacity = value
            suffix: "%"
        }
    }

    Collapse {
        shown: tab.mode === "system"
        SettingRow {
            title: qsTr("Color reference")
            hint: qsTr("Tokens read from your desktop's color system.")
            TokenInspector {
                Layout.fillWidth: true
                tokens: Theme.tokens
            }
        }
    }
}
