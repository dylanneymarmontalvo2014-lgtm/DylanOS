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

    /* ── Color de énfasis del sistema ─────────────────────────────────
     * La app publica `dylanosAccent` (dylanosaccent.h / dylanos_accent.py),
     * que lee `kdeglobals [General] AccentColor`: el color que elige DylanOS
     * Configuration en Personalización. Sin host, o sin clave, es crimson.
     * Los colores de diseño de la paleta crimson se trasladan al acento con
     * `tint()`: mismo giro de tono, saturación proporcional y brillo
     * desplazado según lo saturado que sea cada color, así que con el acento
     * de fábrica todo queda exactamente igual que antes. */
    readonly property color brandCrimson: "#DC143C"
    readonly property color accent: (typeof dylanosAccent !== "undefined" && dylanosAccent && dylanosAccent.color.valid)
        ? dylanosAccent.color : brandCrimson
    readonly property bool accentIsBrand: Qt.colorEqual(accent, brandCrimson)
    // Texto legible sobre el acento: oscuro para acentos claros (ámbar, verde).
    readonly property color accentText: luminance(accent) > 0.4 ? "#0A0A0A" : "#FFFFFF"

    // Sin propiedades auxiliares: escribir una propiedad dentro de una
    // binding la haría depender de cualquier otra llamada y provocaría bucles.
    function _rgba(spec) {
        if (typeof spec === "string") {
            var hex = spec.charAt(0) === "#" ? spec.substring(1) : spec
            var n = parseInt(hex, 16)
            if (hex.length === 8)
                return { r: ((n >> 16) & 255) / 255, g: ((n >> 8) & 255) / 255, b: (n & 255) / 255, a: ((n >>> 24) & 255) / 255 }
            return { r: ((n >> 16) & 255) / 255, g: ((n >> 8) & 255) / 255, b: (n & 255) / 255, a: 1 }
        }
        return { r: spec.r, g: spec.g, b: spec.b, a: spec.a }
    }

    function _hsl(c) {
        var max = Math.max(c.r, c.g, c.b), min = Math.min(c.r, c.g, c.b)
        var l = (max + min) / 2
        var d = max - min
        if (d === 0)
            return { h: -1, s: 0, l: l }
        var s = l > 0.5 ? d / (2 - max - min) : d / (max + min)
        var h = max === c.r ? (c.g - c.b) / d + (c.g < c.b ? 6 : 0)
              : max === c.g ? (c.b - c.r) / d + 2 : (c.r - c.g) / d + 4
        return { h: h / 6, s: s, l: l }
    }

    function luminance(colorSpec) {
        var c = _rgba(colorSpec)
        function lin(v) { return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
    }

    // Traslada un color diseñado sobre crimson (#RRGGBB, #AARRGGBB o color)
    // a la familia del acento actual. Grises y blancos no cambian.
    function tint(designed) {
        var c = _rgba(designed)
        var d = _hsl(c)
        var a = _hsl(_rgba(accent))
        var b = _hsl(_rgba(brandCrimson))
        if (accentIsBrand || d.h < 0)
            return Qt.rgba(c.r, c.g, c.b, c.a)
        var weight = Math.min(1, d.s / b.s)
        var sat = a.h < 0 ? 0 : Math.min(1, d.s * a.s / b.s)
        var hue = a.h < 0 ? 0 : d.h + a.h - b.h
        hue = hue - Math.floor(hue)
        var light = Math.max(0, Math.min(1, d.l + (a.l - b.l) * weight))
        return Qt.hsla(hue, sat, light, c.a)
    }

    // `tint` con transparencia: tintAlpha("#DC143C", 0.22).
    function tintAlpha(designed, factor) {
        var c = tint(designed)
        return Qt.rgba(c.r, c.g, c.b, factor)
    }

    /* ── Marca (branding/colors/dylanos.conf), siguiendo el acento ──── */
    readonly property color crimson: accent
    readonly property color crimsonHover: tint("#FF4565")
    readonly property color crimsonPressed: tint("#A50F2E")
    readonly property color black: "#0A0A0A"
    readonly property color gray: "#1A1A1A"
    readonly property color white: "#FFFFFF"
    readonly property color lightGray: "#B3B3B3"

    /* Gradientes oficiales de la UI */
    readonly property color gradientTop: tint("#E81740")
    readonly property color gradientBottom: tint("#AD0A2A")
    readonly property color gradientHoverTop: tint("#FF2A54")
    readonly property color gradientHoverBottom: tint("#C90E33")
    readonly property color gradientPressedTop: tint("#9C0B28")
    readonly property color gradientPressedBottom: tint("#7A051D")

    /* ── Crimson Glass / Material ─────────────────────────────────────── */
    readonly property color glassTint: tint("#160F13")
    readonly property color glassBorder: tint("#FF5274")
    readonly property color glassSpecular: "#FFFFFF"
    readonly property color glassShadow: "#B0000000"

    // Variantes de material
    readonly property var materialFill: {
        "dark": "#8C0A0A0A",
        "crimson": tint("#8C2A0A12"),
        "light": "#B3F2F2F2"
    }
    readonly property var materialFillTop: {
        "dark": "#B3202024",
        "crimson": tint("#B33C1420"),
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
        "success": "#4CC38A",
        "warning": "#F2B84B",
        "danger": "#FF5C5C",
        "info": "#6FA8FF",

        // Superficies
        "surface": "#0A0A0A",
        "surfaceHover": "#1A1A1A",
        "surfaceStrong": "#2A2A2A",
        "border": "#333333",
        "borderFocus": tint("#FF5274"),

        // Texto
        "textPrimary": "#FFFFFF",
        "textSecondary": "#B3B3B3",
        "textMuted": "#888888",
        "textOnAccent": "#FFFFFF",

        // Inputs
        "fieldBg": "#101010",
        "fieldBorder": "#333333",
        "fieldFocus": tint("#FF5274"),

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

    /* ── Crimson Glass 1.2: sistema de diseño ─────────────────────────────
     * Regla de color: el acento marca estado (activo, foco, selección,
     * acción principal); superficies, bordes y separadores son neutros. */

    // Escala de radios: control < tarjeta < panel < ventana.
    readonly property int radiusXs: 6
    readonly property int radiusSm: 10
    readonly property int radiusMd: 14
    readonly property int radiusLg: 20
    readonly property int radiusXl: 26

    readonly property int space7: 32
    readonly property int space8: 40

    // Escala tipográfica (px) y pesos.
    readonly property int fontSizeHeadline: 24
    readonly property int fontSizeSubtitle: 17
    readonly property int fontSizeLabel: 14
    readonly property int fontWeightRegular: Font.Normal
    readonly property int fontWeightMedium: Font.Medium
    readonly property int fontWeightStrong: Font.DemiBold
    readonly property real lineHeightBody: 1.35
    readonly property real letterSpacingOverline: 0.6

    // Capas de estado: blanco (oscuro) o negro (claro) sobre la superficie.
    readonly property real stateHover: 0.06
    readonly property real statePressed: 0.10
    readonly property real stateSelected: 0.14
    readonly property real disabledOpacity: 0.38

    // Foco de teclado: anillo de 2 px separado 2 px del control.
    readonly property color focusRing: crimsonHover
    readonly property int focusRingWidth: 2
    readonly property int focusRingGap: 2

    // Material del vidrio: relleno grafito, filo neutro y especular blanco.
    // El acento solo aparece como línea interior bajo el especular.
    readonly property color glassFill: "#121014"
    readonly property real glassHairline: 0.08
    readonly property real glassHairlineStrong: 0.14
    readonly property real glassSpecularAlpha: 0.18
    readonly property real glassAccentEdgeAlpha: 0.09

    // Elevación: sombra de contacto por nivel (desplazamiento y, alfa).
    readonly property var elevation: [
        { y: 0, alpha: 0.0 },
        { y: 2, alpha: 0.22 },
        { y: 8, alpha: 0.32 },
        { y: 18, alpha: 0.44 }
    ]

    // Curvas: estándar para cambios de estado, enfática para entradas.
    readonly property int easingStandard: Easing.OutCubic
    readonly property int easingEmphasized: Easing.OutQuint

    // Estados semánticos legibles sobre negro (contraste ≥ 4,5:1 con #121014).
    // El rojo de peligro no sigue el acento.
    readonly property color statusPositive: "#4CC38A"
    readonly property color statusWarning: "#F2B84B"
    readonly property color statusNegative: "#FF5C5C"
    readonly property color statusInfo: "#6FA8FF"
}