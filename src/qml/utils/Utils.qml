pragma Singleton
import QtQuick

// Global stateless helpers. Keep pure; state belongs in composables/.
QtObject {
    function compactCount(count: int): string {
        return count > 99 ? "99+" : String(count)
    }

    function easeOutElastic(x: real): real {
        if (x === 0 || x === 1) return x
        const c4 = (2 * Math.PI) / 3
        return Math.pow(2, -10 * x) * Math.sin((x * 10 - 0.75) * c4) + 1
    }

    // Composite a black SVG overlay against a tinted base, channel by channel.
    function overlayShade(c: color, amount: real): color {
        return Qt.rgba(c.r - amount * Math.min(c.r, 1 - c.r),
                       c.g - amount * Math.min(c.g, 1 - c.g),
                       c.b - amount * Math.min(c.b, 1 - c.b), c.a)
    }

    function alpha(color, a) {
        return Qt.rgba(color.r, color.g, color.b, a)
    }
}
