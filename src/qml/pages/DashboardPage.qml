pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import fartools
import "../components/global" as Global
import "../components/dashboard" as Dashboard
import "../composables"

Pane {
    id: page
    property bool expanded: true
    property bool paused: false
    property var report: ({})
    property var telemetry: ({})
    readonly property real detailProgress: strip.detailProgress
    readonly property bool wide: availableWidth >= 840
    property Global.LayoutMemory memory: Global.LayoutMemory {
        key: "dashboard"
    }
    property bool showSpecs: wide && memory.flag(true)
    readonly property list<color> colors: [Theme.hueColor(0.53), Theme.hueColor(0.94), Theme.hueColor(0.71), Theme.hueColor(0.11), Theme.hueColor(0.41)]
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

    Timer {
        interval: 1000
        running: page.visible && page.Window.window?.visible === true && !page.paused
        triggeredOnStart: true
        repeat: true
        onTriggered: DashboardTools.sample(strip.graphsOnly)
    }
    Connections {
        target: DashboardTools
        function onProcessActionFailed(message) {
            errorLabel.text = message;
            errorDialog.open();
        }
        function onSampled(reportJson) {
            if (page.paused)
                return;
            const next = JSON.parse(reportJson);
            page.telemetry = next;
            if (!strip.graphsOnly && next.processes)
                page.report = next;
        }
    }
    Global.Dialog {
        id: errorDialog
        title: qsTr("Process action failed")
        width: 400
        standardButtons: Dialog.Ok
        contentItem: Label {
            id: errorLabel
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
        }
    }
    ColumnLayout {
        anchors.fill: parent
        spacing: 12
        Dashboard.Telemetry {
            id: strip
            Layout.fillWidth: true
            report: page.telemetry
            colors: page.colors
        }
        Item {
            id: lower
            Layout.fillWidth: true
            Layout.fillHeight: true
            readonly property real panelWidth: Math.max(252, Math.min(360, Math.round(width * 0.28)))
            property real reveal: page.showSpecs ? 1 : 0
            Behavior on reveal {
                NumberAnimation {
                    duration: 400
                    easing.type: Easing.InOutCubic
                }
            }
            clip: true
            Dashboard.ProcessTable {
                anchors.fill: parent
                anchors.rightMargin: page.wide ? (lower.panelWidth + 12) * lower.reveal : 0
                report: page.report
                colors: page.colors
                paused: page.paused
                specsVisible: page.showSpecs
                onProcessAction: (action, targets) => DashboardTools.processAction(action, targets)
                onTogglePause: page.paused = !page.paused
                onToggleSpecs: {
                    page.showSpecs = !page.showSpecs;
                    if (page.wide)
                        page.memory.store.value = page.showSpecs;
                }
            }
            Rectangle {
                anchors.fill: parent
                visible: !page.wide && lower.reveal > 0
                radius: Theme.radius(20)
                color: Theme.scrim
                opacity: lower.reveal
                MouseArea {
                    anchors.fill: parent
                    onClicked: page.showSpecs = false
                }
            }
            Dashboard.SystemSpecs {
                width: lower.panelWidth
                height: lower.height
                x: lower.width - width * lower.reveal
                opacity: lower.reveal
                visible: opacity > 0
                color: page.wide ? Theme.panel : Theme.dialogSurface
                report: page.report
                colors: page.colors
            }
            Shortcut {
                sequence: "Escape"
                enabled: !page.wide && page.showSpecs
                onActivated: page.showSpecs = false
            }
        }
    }
}
