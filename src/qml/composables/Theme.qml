pragma ComponentBehavior: Bound
pragma Singleton
import QtQuick
import QtCore
import fartools
import "../utils/Palettes.js" as Palettes

// M3 colour tokens. Source: desktop Matugen palette (live), else the built-in
// slate/OLED palette tinted by the open feature's logo colour. Add a token: add
// a property below (+ an entry in Palettes.builtin).
QtObject {
    id: root

    // snake_case Matugen tokens, e.g. { primary: "#8ad0ee", ... }
    property var tokens: ({})
    property alias preferBuiltin: store.preferBuiltin
    property alias scheme: store.scheme // light | dark | auto, built-in palette only
    readonly property Settings settings: Settings {
        id: store
        // Not AppConfigLocation: Theme loads before Main.qml sets the app name.
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/FarTools/appearance.ini"
        property bool preferBuiltin: false
        property string scheme: "auto"
        property string mode: "" // default | system | custom; "" = never chosen
        // Custom & Presets. Read only while mode is "custom".
        property string preset: "catppuccin-mocha" // preset id | "imported"
        property string imported: ""
        property string recent: "" // picker's last colors, space separated
        property int opacity: Matugen.canBlur() ? 85 : 100
        property int blur: 1 // none | default (Mica on Windows) | acrylic | mica | mica alt
        property int roundness: 12
        property int borderWidth: 1
        property int borderOpacity: 100
        property bool titleBar: true // our own window buttons instead of the system's frame
    }
    readonly property bool custom: store.mode === "custom"
    readonly property var importedTheme: Palettes.parseTheme(store.imported).tokens
    readonly property var customTokens: (store.preset === "imported" ? importedTheme : Palettes.presets.find(p => p.id === store.preset)?.tokens) ?? Palettes.presets[0].tokens
    readonly property var external: custom ? customTokens : preferBuiltin ? ({}) : tokens
    // A palette from outside the app (desktop or custom) replaces the built-in one.
    readonly property bool fromDesktop: external.surface !== undefined

    // Matugen emits one scheme; infer it from the surface lightness.
    readonly property bool dark: fromDesktop ? Qt.color(external.surface).hslLightness < 0.5 : scheme === "auto" ? Application.styleHints.colorScheme !== Qt.ColorScheme.Light : scheme === "dark"

    readonly property string accent: Palettes.accents[Navigation.current] ?? Palettes.accents.main
    readonly property var lightTokens: Palettes.builtin(accent, false)
    readonly property var darkTokens: Palettes.builtin(accent, true)

    readonly property int paletteDuration: 360
    property bool paletteReady: false
    component PaletteFade: Behavior {
        enabled: root.paletteReady
        ColorAnimation {
            duration: root.paletteDuration
            easing.type: Easing.InOutCubic
        }
    }

    property color secondary: c("secondary")
    property color tertiary: c("tertiary")
    property color primary: c("primary")
    // Buttons and icons: accent deep enough for white in light built-in mode. Pair with primaryText.
    property color primaryFill: fromDesktop || dark ? c("primary") : Palettes.lightFill(accent)
    property color primaryText: c("on_primary")
    // Checked switch track. A control needs only 3:1, so Alter light can be brighter than its text.
    readonly property color switchFill: accent === Palettes.accents.alter ? primaryFill : primary
    property color primaryContainer: c("primary_container")
    property color primaryContainerText: c("on_primary_container")
    property color secondaryContainer: c("secondary_container")
    property color secondaryContainerText: c("on_secondary_container")
    property color error: c("error")
    property color surface: c("surface")
    property color surfaceText: c("on_surface")
    // Logo lettering overlaps the mark, so keep its tone between the surface and text.
    property color logoIcon: {
        const accent = Qt.color(c("primary"));
        return Qt.hsla(accent.hslHue, Math.min(1, accent.hslSaturation * 1.4), dark ? 0.44 : 0.58, 1);
    }
    // Built-in palette keeps each logo's own colour, lifted on black when too dark.
    function logoColor(id: string): color {
        const own = Palettes.accents[id];
        if (fromDesktop || !own)
            return logoIcon;
        return dark ? Palettes.legible(own, "#000000", true, 3) : own;
    }
    property color surfaceVariantText: c("on_surface_variant")
    property color surfaceContainerLow: c("surface_container_low")
    property color surfaceContainer: c("surface_container")
    property color surfaceContainerHigh: c("surface_container_high")
    property color outline: c("outline")
    property color outlineVariant: c("outline_variant")
    // Animate only palette inputs; derived surfaces follow without a second fade.
    PaletteFade on secondary {}
    PaletteFade on tertiary {}
    PaletteFade on primary {}
    PaletteFade on primaryFill {}
    PaletteFade on primaryText {}
    PaletteFade on primaryContainer {}
    PaletteFade on primaryContainerText {}
    PaletteFade on secondaryContainer {}
    PaletteFade on secondaryContainerText {}
    PaletteFade on error {}
    PaletteFade on surface {}
    PaletteFade on surfaceText {}
    PaletteFade on logoIcon {}
    PaletteFade on surfaceVariantText {}
    PaletteFade on surfaceContainerLow {}
    PaletteFade on surfaceContainer {}
    PaletteFade on surfaceContainerHigh {}
    PaletteFade on outline {}
    PaletteFade on outlineVariant {}

    // Keep the picker spectrum at the active accent's tone rather than full HSV brightness.
    function hueColor(hue: real): color {
        return Qt.hsla(hue, Math.max(0.36, Math.min(primary.hslSaturation, 0.68)), primary.hslLightness, 1);
    }
    readonly property color documentPreset: "#0084FF"
    readonly property color audioPreset: "#FF5662"
    readonly property color picturePreset: "#FFBD00"
    readonly property color videoPreset: "#9944EA"
    readonly property list<color> presetColors: [primary, secondary, tertiary, error, hueColor(0.09), hueColor(0.16), hueColor(0.36), hueColor(0.50), hueColor(0.76)]
    // Vivid, well separated hues for Space's cards. Neighbours must not look alike.
    readonly property list<color> chartColors: [0.98, 0.07, 0.71, 0.91, 0.55, 0.42, 0.65].map(hue => Qt.hsla(hue, 0.92, 0.5, 1))
    readonly property color dialogInset: Qt.tint(dialogSurface, Qt.alpha(surface, 0.28))
    readonly property color disabledText: Qt.alpha(surfaceText, 0.38)
    readonly property color disabledContainer: Qt.alpha(surfaceText, 0.12)
    readonly property color folderPaper: "#F5F9FF"
    readonly property color folderGlyph: "#FFFFFF"
    function presetGlyph(tint: color): color {
        return Qt.darker(tint, 1.15).hslLightness > 0.6 ? (dark ? surface : surfaceText) : folderGlyph;
    }

    // M3 type scale (px). Material style has none; use `font.pixelSize: Theme.type.x`.
    readonly property var type: ({
            headlineMedium: 28,
            titleLarge: 22,
            titleMedium: 16,
            labelLarge: 14,
            labelMedium: 12,
            bodySmall: 12
        })

    // Default uses compositor blur on Hyprland and Acrylic on Windows.
    // Never exactly 1: Qt would mark the Wayland surface opaque and not undo it on a
    // switch to the desktop palette, and Hyprland skips blur behind opaque surfaces.
    readonly property bool acrylic: Qt.platform.os === "windows" && Matugen.canBlur()
    readonly property bool linuxBlur: Qt.platform.os === "linux" && !fromDesktop && !custom && Matugen.canBlur()
    readonly property real glass: custom ? Math.min(0.996, clamp(store.opacity, 40, 100) / 100) : fromDesktop ? 0.72 : acrylic ? 0.6 : linuxBlur ? (dark ? 0.70 : 0.55) : 0.996
    readonly property color dialogSurface: Qt.tint(surfaceContainerHigh, Qt.alpha(primary, dark ? 0.12 : 0.04))
    readonly property color scrim: Qt.alpha(Qt.tint(dark ? surface : surfaceText, Qt.alpha(dark ? primaryContainer : primary, dark ? 0.32 : 0.16)), 0.40)
    readonly property color window: Qt.rgba(surface.r, surface.g, surface.b, glass)
    // Outlined cards: white in the built-in light palette, unfilled elsewhere.
    function cardFill(state: color): color {
        return fromDesktop || dark ? state : Qt.tint(surfaceContainer, state);
    }
    // Card headings: accent with the built-in palette, plain text on desktop colours.
    readonly property color cardTitle: fromDesktop ? surfaceText : primary
    // Dropdowns match the cards in the built-in palette.
    readonly property color menuSurface: fromDesktop ? surfaceContainerHigh : surfaceContainer
    // Outlines. Card outline is built-in palette only unless Custom sets it.
    readonly property int lineWidth: custom ? clamp(store.borderWidth, 0, 4) : 1
    readonly property color lineColor: custom ? Qt.alpha(outlineVariant, clamp(store.borderOpacity, 0, 100) / 100) : outlineVariant
    readonly property int cardBorderWidth: custom ? lineWidth : fromDesktop ? 0 : 1
    readonly property color cardBorder: custom ? lineColor : fromDesktop ? "transparent" : Qt.alpha(outlineVariant, 0.7)
    // Custom roundness is the radius of a 12px surface; others scale with it, so
    // the default looks like stock. Pills use pill() instead.
    function radius(base: int): int {
        return custom && base < 100 ? Math.round(base * clamp(store.roundness, 0, 24) / 12) : base;
    }
    // Corner of a control that is a pill by default.
    function pill(height: real): real {
        return custom ? Math.min(height / 2, clamp(store.roundness, 0, 24)) : height / 2;
    }
    function clamp(value: int, low: int, high: int): int {
        return Math.max(low, Math.min(high, value));
    }

    // Compositor blur behind the window. Anything but "default" needs OS support.
    readonly property int blur: custom ? store.blur : acrylic ? 2 : 1
    property bool blurTouched: false
    function applyBlur() {
        if (blur === 1 && !blurTouched && Qt.platform.os !== "windows")
            return;
        blurTouched = blur !== 1;
        Matugen.blur(blur, dark, store.titleBar);
    }
    onBlurChanged: applyBlur()
    // Windows only: Qt resets the frame with the window flags, and Mica has a dark variant.
    readonly property string frameState: store.titleBar + " " + dark
    onFrameStateChanged: {
        if (Qt.platform.os === "windows")
            Qt.callLater(applyBlur);
    }
    // A window re-shown from the tray is new to the compositor.
    property Connections reblur: Connections {
        target: Application
        function onStateChanged() {
            if (Application.state === Qt.ApplicationActive)
                root.applyBlur();
        }
    }
    readonly property color panel: Qt.alpha(surfaceContainer, custom ? glass : fromDesktop ? 0.55 : acrylic ? 0.8 : 1)

    function c(name) {
        return external[name] ?? (dark ? darkTokens : lightTokens)[name];
    }

    function apply(text) {
        if (text === "") {
            tokens = ({});
            return;
        }
        try {
            const raw = JSON.parse(text);
            const t = ({});
            for (const k in raw)
                if (typeof raw[k] === "string" && /^#[0-9a-fA-F]{6,8}$/.test(raw[k]))
                    t[k] = raw[k];
            tokens = t;
        } catch (e) {
            console.warn("matugen: ignoring unreadable palette: " + e);
        }
    }

    property string lastStamp: "\u0000"

    property Timer poll: Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const s = Matugen.stamp();
            if (s === root.lastStamp)
                return;
            root.lastStamp = s;
            root.apply(Matugen.read());
            root.paletteReady = true;
        }
    }
}
