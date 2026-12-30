pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import fartools
import "../../composables"
import "../../utils"
import "../global" as Global

// One rule from Rename.schema. Values live in the page; edits go out through `edited`.
Pane {
    id: card
    required property var rule
    required property int number
    required property var values
    readonly property bool active: values.enabled
    signal edited(string field, var value)
    signal reset
    signal browse

    padding: 12
    background: Rectangle {
        radius: Theme.radius(16)
        color: card.active ? Utils.alpha(Theme.primary, 0.08) : Utils.alpha(Theme.surfaceText, 0.04)
        border.width: Theme.lineWidth
        border.color: card.active ? Utils.alpha(Theme.primary, 0.5) : Theme.cardBorder
        Behavior on color {
            ColorAnimation {
                duration: 400
                easing.type: Easing.OutCubic
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: 400
                easing.type: Easing.OutCubic
            }
        }
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 8

        RowLayout {
            spacing: 8
            Label {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: card.number
                font.pixelSize: Theme.type.labelMedium
                color: card.active ? Theme.primaryText : Theme.surfaceVariantText
                background: Rectangle {
                    radius: Theme.pill(height)
                    color: card.active ? Theme.primaryFill : Theme.surfaceContainerHigh
                }
            }
            Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: card.rule.title
                elide: Text.ElideRight
                color: Theme.cardTitle
                font.pixelSize: Theme.type.labelLarge
                font.weight: Font.Medium
            }
            Global.ActionToolButton {
                id: resetButton
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                padding: 0
                icon.width: 20
                icon.height: 20
                text: qsTr("Reset rule")
                icon.source: "../../assets/icons/history-line-duotone.svg"
                onClicked: card.reset()
                // Stock hover circle is smaller than the button; fill the switch height.
                background: Global.RoundedState {
                    control: resetButton
                    radius: Theme.pill(height)
                }
                Global.HoverTip {}
            }
            Global.Switch {
                Accessible.name: qsTr("Enable %1").arg(card.rule.title)
                Binding on checked {
                    value: card.active
                }
                onClicked: card.edited("enabled", checked)
            }
        }

        // Spans are sixths; GridLayout sizes spanned columns by content instead.
        Flow {
            id: grid
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: card.rule.fields
                Column {
                    id: cell
                    required property var modelData
                    readonly property var value: card.values[modelData.k]
                    width: Math.max(0, Math.floor((grid.width + grid.spacing) * modelData.span / 6 - grid.spacing))
                    spacing: 4

                    Label {
                        width: parent.width
                        visible: cell.modelData.type !== "check"
                        text: cell.modelData.label
                        elide: Text.ElideRight
                        font.pixelSize: Theme.type.labelMedium
                        color: Theme.surfaceVariantText
                    }
                    Loader {
                        width: parent.width
                        sourceComponent: ({
                                text: textField,
                                num: numberField,
                                opt: optionField,
                                check: checkField,
                                dir: folderField
                            })[cell.modelData.type]
                    }

                    Component {
                        id: textField
                        Global.CompactField {
                            compact: true
                            hint: cell.modelData.hint
                            Accessible.name: cell.modelData.label
                            Binding on text {
                                value: cell.value
                            }
                            onTextEdited: card.edited(cell.modelData.k, text)
                        }
                    }
                    Component {
                        id: numberField
                        Global.CompactField {
                            id: numberInput
                            compact: true
                            Accessible.name: cell.modelData.label
                            inputMethodHints: Qt.ImhFormattedNumbersOnly
                            validator: IntValidator {
                                bottom: cell.modelData.min
                                top: cell.modelData.max
                                locale: "C"
                            }
                            Binding on text {
                                value: String(cell.value)
                            }
                            function step(by) {
                                card.edited(cell.modelData.k, Math.max(cell.modelData.min, Math.min(cell.modelData.max, cell.value + by)));
                            }
                            Keys.onUpPressed: step(1)
                            Keys.onDownPressed: step(-1)
                            onTextEdited: if (acceptableInput)
                                card.edited(cell.modelData.k, Number(text) || 0)
                            // Half-typed input never reaches the rule; show the value in use.
                            onActiveFocusChanged: if (!activeFocus)
                                text = String(cell.value)
                        }
                    }
                    Component {
                        id: optionField
                        Global.ComboBox {
                            compact: true
                            model: cell.modelData.options
                            Accessible.name: cell.modelData.label
                            Binding on currentIndex {
                                value: cell.modelData.options.indexOf(cell.value)
                            }
                            onActivated: index => card.edited(cell.modelData.k, cell.modelData.options[index])
                        }
                    }
                    Component {
                        id: checkField
                        RowLayout {
                            spacing: 0
                            Global.SelectBox {
                                rowPressed: tap.pressed
                                Accessible.name: cell.modelData.label
                                Binding on checked {
                                    value: cell.value
                                }
                                onClicked: card.edited(cell.modelData.k, checked)
                            }
                            Label {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: cell.modelData.label
                                elide: Text.ElideRight
                                font.pixelSize: Theme.type.labelMedium
                                TapHandler {
                                    id: tap
                                    onTapped: card.edited(cell.modelData.k, !cell.value)
                                }
                            }
                        }
                    }
                    Component {
                        id: folderField
                        RowLayout {
                            spacing: 4
                            Global.CompactField {
                                Layout.fillWidth: true
                                compact: true
                                readOnly: true
                                hint: qsTr("Choose folder")
                                text: cell.value ? Neat.displayPath(cell.value) : ""
                            }
                            Global.ActionToolButton {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                icon.width: 16
                                icon.height: 16
                                text: qsTr("Choose destination folder")
                                icon.source: "../../assets/icons/folder-search.svg"
                                onClicked: card.browse()
                                Global.HoverTip {}
                            }
                        }
                    }
                }
            }
        }
    }
}
