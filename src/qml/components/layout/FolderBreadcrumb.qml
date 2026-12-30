pragma ComponentBehavior: Bound
import QtQuick
import "../global" as Global
import QtCore
import QtQuick.Controls.impl as Impl
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "../../composables"
import "../../utils"

RowLayout {
    id: bar
    required property url location
    required property bool canGoBack
    required property bool canGoForward
    property string bindingName: ""
    property string relativePath: ""
    readonly property bool boundFolder: bindingName.length > 0
    property bool selectable: !boundFolder
    signal navigateRelative(string destination)
    signal navigate(url destination)
    signal back
    signal forward
    signal reset
    signal selectFolder(url folder)

    spacing: 4

    readonly property var segments: location.toString().slice("file:///".length).split("/").filter(Boolean)
    readonly property bool drive: segments.length > 0 && /^[a-z]:$/i.test(segments[0])
    readonly property string rootUrl: "file:///" + (drive ? segments[0] + "/" : "")
    readonly property var parts: boundFolder ? relativePath.split("/").filter(Boolean) : segments.slice(drive ? 1 : 0)
    readonly property string home: StandardPaths.writableLocation(StandardPaths.HomeLocation).toString()
    readonly property bool inHome: !boundFolder && home !== "" && (location.toString() === home || location.toString().startsWith(home + "/"))
    readonly property int offset: inHome ? home.slice(rootUrl.length).split("/").filter(Boolean).length : 0
    readonly property var visibleParts: parts.slice(offset)
    function visit(count) {
        const path = parts.slice(0, count).join("/");
        if (boundFolder)
            navigateRelative(path);
        else
            navigate(rootUrl + path);
    }

    // Keep shared ancestors alive so only the new suffix animates.
    ListModel {
        id: crumbs
    }
    onVisiblePartsChanged: {
        let shared = 0;
        while (shared < crumbs.count && shared < visibleParts.length && crumbs.get(shared).segment === visibleParts[shared])
            ++shared;
        if (shared < crumbs.count)
            crumbs.remove(shared, crumbs.count - shared);
        for (let i = shared; i < visibleParts.length; ++i)
            crumbs.append({
                segment: visibleParts[i]
            });
    }

    component CrumbButton: Global.Button {
        required property bool current
        flat: true
        hoverEnabled: true
        Material.elevation: 0
        topInset: 0
        bottomInset: 0
        implicitHeight: 32
        implicitWidth: implicitContentWidth + leftPadding + rightPadding
        leftPadding: 8
        rightPadding: 8
        verticalPadding: 0
        spacing: 8
        font.pixelSize: Theme.type.labelMedium
        font.weight: current ? Font.DemiBold : Font.Medium
        Material.foreground: current ? Theme.surfaceText : Theme.surfaceVariantText
    }

    NavButton {
        text: qsTr("Back")
        icon.source: "../../assets/icons/arrow-left.svg"
        enabled: bar.canGoBack
        onClicked: bar.back()
    }
    NavButton {
        text: qsTr("Forward")
        icon.source: "../../assets/icons/arrow-right.svg"
        enabled: bar.canGoForward
        onClicked: bar.forward()
    }
    NavButton {
        text: qsTr("Up")
        icon.source: "../../assets/icons/arrow-up.svg"
        enabled: bar.parts.length > 0
        onClicked: bar.visit(bar.parts.length - 1)
    }
    Global.CardPane {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 0
        padding: 4
        Material.background: Theme.panel
        Material.roundedScale: Material.FullScale
        Material.elevation: 0
        RowLayout {
            anchors.fill: parent
            spacing: 4
            CrumbButton {
                current: bar.visibleParts.length === 0
                Layout.maximumWidth: bar.boundFolder ? Math.max(64, bar.width * 0.32) : Infinity
                text: bar.boundFolder ? bar.bindingName : bar.inHome ? qsTr("Home") : (bar.drive ? bar.segments[0] : "/")
                icon.source: bar.boundFolder ? "../../assets/icons/link.svg" : bar.inHome ? "../../assets/icons/house.svg" : "../../assets/icons/hard-drive.svg"
                icon.width: 14
                icon.height: 14
                onClicked: bar.boundFolder ? bar.visit(0) : bar.navigate(bar.inHome ? bar.home : bar.rootUrl)
            }
            Flickable {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 0
                Layout.preferredHeight: trail.implicitHeight
                clip: true
                contentWidth: trail.width
                contentHeight: height
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.horizontal: Global.ScrollThumb {}
                onContentWidthChanged: returnToEnd()
                onWidthChanged: returnToEnd()
                function returnToEnd() {
                    contentX = Math.max(0, contentWidth - width);
                }

                Row {
                    id: trail
                    anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: crumbs
                        Row {
                            id: crumb
                            spacing: 4
                            required property int index
                            required property string segment
                            property real progress
                            opacity: Math.min(1, progress * 3)
                            transform: Translate {
                                x: 28 * (1 - Utils.easeOutElastic(crumb.progress))
                            }
                            NumberAnimation on progress {
                                from: 0
                                to: 1
                                duration: 1200
                            }
                            Impl.ColorImage {
                                anchors.verticalCenter: parent.verticalCenter
                                source: "../../assets/icons/chevron-down.svg"
                                sourceSize: Qt.size(12, 12)
                                rotation: -90
                                color: Theme.surfaceVariantText
                            }
                            CrumbButton {
                                current: crumb.index === bar.visibleParts.length - 1
                                text: bar.boundFolder ? crumb.segment : decodeURIComponent(crumb.segment)
                                onClicked: bar.visit(bar.offset + crumb.index + 1)
                            }
                        }
                    }
                }
            }
            NavButton {
                text: bar.boundFolder ? qsTr("Return to binding") : qsTr("Reset path to Home")
                icon.source: "../../assets/icons/x.svg"
                onClicked: bar.reset()
                Material.background: 'transparent'
            }
        }
    }
    NavButton {
        visible: bar.selectable
        text: qsTr("Select folder")
        icon.source: "../../assets/icons/check.svg"
        Material.background: Theme.primaryFill
        Material.foreground: Theme.primaryText
        icon.color: Theme.primaryText
        onClicked: bar.selectFolder(bar.location)
    }
}
