pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.impl as Impl
import QtQuick.Layouts
import "../global" as Global
import "../../composables"
import "Metrics.js" as Metrics

Rectangle {
    id: panel
    required property var report
    required property var colors
    radius: Theme.radius(20)
    color: Theme.panel
    border.width: Theme.cardBorderWidth
    border.color: Theme.cardBorder

    component Spec: RowLayout {
        id: spec
        required property string icon
        required property string title
        required property string value
        property string detail: ""
        property color tint: Theme.primary
        Layout.fillWidth: true
        spacing: 12
        Rectangle {
            Layout.alignment: Qt.AlignTop
            implicitWidth: 32
            implicitHeight: 32
            radius: Theme.radius(12)
            color: Qt.alpha(spec.tint, 0.14)
            Impl.ColorImage {
                anchors.centerIn: parent
                source: "../../assets/icons/" + spec.icon + ".svg"
                sourceSize: Qt.size(20, 20)
                color: spec.tint
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 0
            spacing: 4
            Label {
                text: spec.title
                font.pixelSize: Theme.type.labelMedium
                color: Theme.surfaceVariantText
            }
            Label {
                Layout.fillWidth: true
                text: spec.value
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                font.pixelSize: Theme.type.labelLarge
                font.weight: Font.DemiBold
            }
            Label {
                Layout.fillWidth: true
                visible: !!text
                text: spec.detail
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                font.pixelSize: Theme.type.bodySmall
                color: Theme.surfaceVariantText
            }
        }
    }
    Label {
        id: heading
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: 16
        text: qsTr("System specifications")
        color: Theme.cardTitle
        font.pixelSize: Theme.type.titleMedium
        font.weight: Font.DemiBold
    }
    Flickable {
        anchors.top: heading.bottom
        anchors.topMargin: 20
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        width: parent.width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentHeight: specs.implicitHeight
        ScrollBar.vertical: Global.ScrollThumb {}
        ColumnLayout {
            id: specs
            x: 16
            width: parent.width - 32
            spacing: 20
            Spec {
                title: panel.report.host || qsTr("Operating system")
                icon: "monitor"
                value: panel.report.os || '—'
                detail: panel.report.kernel ? qsTr("Kernel %1").arg(panel.report.kernel) : ''
            }
            Spec {
                title: qsTr("Processor")
                icon: "cpu"
                tint: panel.colors[0]
                value: panel.report.cpuName || '—'
                detail: panel.report.threads ? qsTr("%1 cores · %2 threads").arg(panel.report.cores ?? '—').arg(panel.report.threads) : ''
            }
            Spec {
                visible: !!panel.report.gpuName
                title: qsTr("Graphics")
                icon: "video"
                tint: panel.colors[1]
                value: panel.report.gpuName ?? ''
            }
            Spec {
                title: qsTr("Memory")
                icon: "layers"
                tint: panel.colors[2]
                value: Metrics.bytes(panel.report.totalRam)
                detail: panel.report.totalRam ? qsTr("%1 available").arg(Metrics.bytes(panel.report.totalRam - panel.report.ram)) : ''
            }
            Repeater {
                model: panel.report.disks?.length ?? 0
                Spec {
                    required property int index
                    readonly property var disk: panel.report.disks[index]
                    title: qsTr("Storage")
                    icon: disk.path === "/" ? "monitor" : disk.removable ? "usb" : "hard-drive"
                    tint: panel.colors[3]
                    value: disk.name || qsTr("File System")
                    detail: disk.total ? qsTr("%1 free of %2").arg(Metrics.bytes(disk.free)).arg(Metrics.bytes(disk.total)) : ""
                }
            }
            Spec {
                title: qsTr("Network interfaces")
                icon: "link"
                tint: panel.colors[4]
                value: panel.report.interfaces?.join(', ') || '—'
            }
        }
    }
}
