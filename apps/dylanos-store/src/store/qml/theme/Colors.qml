pragma Singleton
import QtQuick
import ThemeTokens

// Single source of truth for colour. Values mirror the React prototype (src/index.css).
// Los tonos de marca y los neutros teñidos siguen el color de énfasis del
// sistema (Configuration → Personalización) mediante ThemeTokens.tint(); con
// el acento de fábrica (crimson) son exactamente los del prototipo. Los
// colores de peligro (red*, danger*) se quedan rojos a propósito.
QtObject {
    // QtObject no admite hijos: la paleta del sistema va como propiedad.
    readonly property SystemPalette systemPalette: SystemPalette { colorGroup: SystemPalette.Active }
    readonly property bool dark: systemPalette.window.hsvValue < 0.5
    readonly property color bg: ThemeTokens.tint(dark ? "#070405" : "#f4f2f2")
    readonly property color panel: ThemeTokens.tint(dark ? "#0f0a0b" : "#ffffff")
    readonly property color surface: ThemeTokens.tint(dark ? "#170f11" : "#ffffff")
    readonly property color surface2: ThemeTokens.tint(dark ? "#1f1416" : "#f5f2f2")
    readonly property color surfaceHover: ThemeTokens.tint(dark ? "#2b1c1f" : "#eee9e9")
    readonly property color line: ThemeTokens.tint(dark ? "#2a1a1d" : "#d9d0d1")
    readonly property color fg: ThemeTokens.tint(dark ? "#f4eeee" : "#211a1b")
    readonly property color dim: ThemeTokens.tint(dark ? "#b3a6a8" : "#655b5d")
    readonly property color faint: ThemeTokens.tint(dark ? "#8a7b7e" : "#817679")
    readonly property color crimson: ThemeTokens.tint(dark ? "#c0181f" : "#a50f2e")
    readonly property color crimsonHi: ThemeTokens.tint(dark ? "#e02a31" : "#a50f2e")
    // Texto legible sobre crimson/crimsonHi (oscuro con acentos claros).
    readonly property color textOnCrimson: ThemeTokens.luminance(crimson) > 0.4 ? "#0A0A0A" : "#FFFFFF"
    // Tonos de énfasis para enlaces, iconos y pestañas activas; los red* son de peligro.
    readonly property color accent300: ThemeTokens.tint(red300)
    readonly property color accent400: ThemeTokens.tint(red400)
    readonly property color accent500: ThemeTokens.tint(red500)
    readonly property color ok: "#3ecf8e"
    readonly property color warn: "#f2b84b"
    readonly property color red300: dark ? "#ff8087" : "#a50f2e"
    readonly property color red400: dark ? "#ff6b72" : "#b20d32"
    readonly property color red500: dark ? "#ff5058" : "#b20d32"
    readonly property color dangerLine: dark ? "#6b1a1f" : "#e1adb2"
    readonly property color dangerBg: dark ? "#2a0d10" : "#fff0f1"
    readonly property color dangerHover: dark ? "#3a0f13" : "#ffe3e5"

    function alpha(c, a) { const k = Qt.color(c); return Qt.rgba(k.r, k.g, k.b, a) }
    function tint(c) { return ThemeTokens.tint(c) }
    function white(a) { return dark ? Qt.rgba(1, 1, 1, a) : Qt.rgba(0, 0, 0, a) }
    readonly property color surface70: alpha(surface, 0.7)
    readonly property color surface60: alpha(surface, 0.6)
    readonly property color surface50: alpha(surface, 0.5)
}
