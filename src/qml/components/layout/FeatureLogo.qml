import QtQuick
import QtQuick.Shapes
import QtQuick.VectorImage
import "../../composables"

// Stylized artwork with the built-in palette, tinted SVG otherwise.
Item {
    id: logo
    required property string feature
    readonly property bool stylized: !Theme.fromDesktop && feature.length > 0
    readonly property string artwork: feature === "main" ? "tools" : feature
    Accessible.role: Accessible.Graphic

    Image {
        anchors.fill: parent
        visible: logo.stylized
        source: logo.stylized ? "../../assets/logo/stylized/" + logo.artwork + ".png" : ""
        fillMode: Image.PreserveAspectFit
        mipmap: true
    }

    VectorImage {
        anchors.fill: parent
        visible: !logo.stylized
        source: logo.feature ? "../../assets/logo/" + logo.feature + ".svg" : ""
        fillMode: VectorImage.PreserveAspectFit
        preferredRendererType: VectorImage.CurveRenderer

        // Qt exposes SVG group IDs as object names and path IDs as svg_path:<id>.
        function tint(node, layer) {
            if (!node)
                return;
            const name = node.objectName.replace(/^svg_path:/, "");
            if (name === "icon" || name === "text")
                layer = name;
            if (node instanceof ShapePath && layer) {
                node.fillColor = Qt.binding(() => layer === "icon" ? Theme.logoColor(logo.feature) : Theme.surfaceText);
            }
            if (node.data) {
                for (const child of node.data)
                    tint(child, layer);
            }
        }
        onGeneratedItemChanged: tint(generatedItem, "")
    }
}
