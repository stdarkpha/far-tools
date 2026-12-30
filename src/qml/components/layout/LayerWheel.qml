import QtQuick
import org.kde.layershell as Layer
import fartools

QuickWheel {
    objectName: "fartoolsWheel"
    layerSurface: true
    Layer.Window.activateOnShow: false
    Layer.Window.scope: "fartools-wheel"
    Layer.Window.layer: Layer.Window.LayerOverlay
    Layer.Window.anchors: selection.cursor ? Layer.Window.AnchorLeft | Layer.Window.AnchorTop : Layer.Window.AnchorNone
    Layer.Window.exclusionZone: -1
    Layer.Window.wantsToBeOnActiveScreen: true
    Layer.Window.keyboardInteractivity: Layer.Window.KeyboardInteractivityOnDemand
    Component.onCompleted: QuickTools.installWheelMask()
}
