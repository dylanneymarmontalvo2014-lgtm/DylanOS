pragma Singleton
import QtQuick

/* DylanOS Theme Tokens — tokens visuales compartidos para todas las apps.
 *
 * Este singleton proporciona la paleta oficial, espaciado, radios, tipografía
 * y movimiento para mantener la coherencia visual entre Configuration,
 * Workspace, Spotlight, Explorer, Store, Process y widgets.
 *
 * Instalado en /usr/share/dylanos/qml/ThemeTokens/ por stage.py
 * Importar con: import ThemeTokens
 *
 * No declarar colores literales en el código de las apps: usar ThemeTokens.accent, etc.
 * Qt parsea colores de 8 dígitos como #AARRGGBB (NO #RRGGBBAA de CSS).
 */
QtObject {
    id: themeTokens

    /* ── Marca (branding/colors/dylanos.conf) ──────────────────────────── */
    readonly property color crimson: "#DC143C"
    readonly property color crimsonHover: "#FF4565"
    readonly property color crimsonPressed: "#A50F2E"
    readonly property color black: "#0A0A0A"
    readonly property color gray: "#1A1A1A"
    readonly property color white: "#FFFFFF"
    readonly property color lightGray: "#B3B3B3"

    /* Gradientes oficiales de la UI */
    readonly property color gradientTop: "#E81740"
    readonly property color gradientBottom: "#AD0A2A"
    readonly property color gradientHoverTop: "#FF2A54"
    readonly property color gradientHoverBottom: "#C90E33"
    readonly property color gradientPressedTop: "#9C0B28"
    readonly property color gradientPressedBottom: "#7A051D"

    /* ── Crimson Glass / Material ─────────────────────────────────────── */
    readonly property color glassTint: "#160F13"
    readonly property color glassBorder: "#FF5274"
    readonly property color glassSpecular: "#FFFFFF"
    readonly property color glassShadow: "#B0000000"

    // Variantes de material
    readonly property var materialFill: {
        "dark": "#8C0A0A0A",
        "crimson": "#8C2A0A12",
        "light": "#B3F2F2F2"
    }
    readonly property var materialFillTop: {
        "dark": "#B3202024",
        "crimson": "#B33C1420",
        "light": "#CCC9C9CC"
    }
    readonly property var materialText: {
        "dark": "#FFFFFF",
        "crimson": "#FFFFFF",
        "light": "#0A0A0A"
    }
    readonly property var materialTextSecondary: {
        "dark": "#B3B3B3",
        "crimson": "#D8C8CE",
        "light": "#4A4A4A"
    }
    readonly property real materialOpacity: 0.55
    readonly property real materialOpacityPerformance: 0.92

    /* ── Geometría ────────────────────────────────────────────────────── */
    readonly property int radiusWindow: 26
    readonly property int radiusCard: 14
    readonly property int radiusTile: 11
    readonly property int radiusControl: 10
    readonly property int radiusWidget: 22
    readonly property int radiusInner: 14
    readonly property int radiusControlWidget: 10

    // Retícula de 4 puntos: todo el espaciado interior es múltiplo
    readonly property int space1: 4
    readonly property int space2: 8
    readonly property int space3: 12
    readonly property int space4: 16
    readonly property int space5: 20
    readonly property int space6: 24

    /* ── Tipografía ───────────────────────────────────────────────────── */
    // Inter es la fuente oficial del escritorio
    readonly property string fontFamily: "Inter"
    readonly property int fontSizeDisplay: 42
    readonly property int fontSizeTitle: 20
    readonly property int fontSizeHeading: 15
    readonly property int fontSizeBody: 13
    readonly property int fontSizeCaption: 11

    /* ── Movimiento ───────────────────────────────────────────────────── */
    readonly property int durationFast: 120
    readonly property int durationNormal: 180
    readonly property int durationSlow: 250

    /* ── Semántica de colores para componentes ────────────────────────── */
    readonly property var semantic: {
        // Estados
        "success": "#2E7D32",
        "warning": "#F57F17",
        "danger": "#C62828",
        "info": "#1565C0",

        // Superficies
        "surface": "#0A0A0A",
        "surfaceHover": "#1A1A1A",
        "surfaceStrong": "#2A2A2A",
        "border": "#333333",
        "borderFocus": "#FF5274",

        // Texto
        "textPrimary": "#FFFFFF",
        "textSecondary": "#B3B3B3",
        "textMuted": "#888888",
        "textOnAccent": "#FFFFFF",

        // Inputs
        "fieldBg": "#101010",
        "fieldBorder": "#333333",
        "fieldFocus": "#FF5274",

        // Sidebar / Paneles
        "sidebarBg": "#0A0A0A",
        "sidebarBorder": "#222222",
    }

    /* ── Helper: alpha mix ────────────────────────────────────────────── */
    property color _alphaScratch: "transparent"
    function alpha(colorSpec, factor) {
        _alphaScratch = colorSpec
        return Qt.rgba(_alphaScratch.r, _alphaScratch.g, _alphaScratch.b, factor)
    }

    /* ── Helper: variant colors ───────────────────────────────────────── */
    function materialFill(variant) {
        var fills = {
            "dark": "#8C0A0A0A",
            "crimson": "#8C2A0A12",
            "light": "#B3F2F2F2"
        }
        return fills[variant] || fills["dark"]
    }

    function materialFillTop(variant) {
        var fills = {
            "dark": "#B3202024",
            "crimson": "#B33C1420",
            "light": "#CCC9C9CC"
        }
        return fills[variant] || fills["dark"]
    }

    function materialText(variant) {
        var texts = {
            "dark": "#FFFFFF",
            "crimson": "#FFFFFF",
            "light": "#0A0A0A"
        }
        return texts[variant] || texts["dark"]
    }

    function materialTextSecondary(variant) {
        var texts = {
            "dark": "#B3B3B3",
            "crimson": "#D8C8CE",
            "light": "#4A4A4A"
        }
        return texts[variant] || texts["dark"]
    }
}