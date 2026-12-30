pragma Singleton
import QtQuick
import ThemeTokens

// Tokens de diseño del prototipo DylanOS Configuration — usa ThemeTokens compartido.
// Los colores y valores base vienen de ThemeTokens; aquí solo se añaden
// propiedades específicas de Configuration (breakpoints, sidebar, etc.).
QtObject {
    id: theme

    property bool dark: true

    // Breakpoints de ventana (Main.qml enlaza `compact` al ancho real):
    // compacto < 1024 px (sidebar de iconos), mediano < 1360 px, amplio ≥ 1360.
    property bool compact: false

    // Radios específicos de Configuration
    readonly property int radiusWindow: 26
    readonly property int radiusCard: 14
    readonly property int radiusTile: 11
    readonly property int radiusControl: 10
    readonly property int sidebarWidth: 338

    // Delegar a ThemeTokens para colores, radios base, tipografía y movimiento
    readonly property color accent: ThemeTokens.crimson
    readonly property color accentStrong: ThemeTokens.crimsonHover
    readonly property color accentPressed: ThemeTokens.crimsonPressed
    // Texto sobre el acento: oscuro con acentos claros (ámbar, verde).
    readonly property color accentText: ThemeTokens.accentText
    readonly property color glassTint: ThemeTokens.glassTint
    readonly property color glassBorder: ThemeTokens.glassBorder
    readonly property color glassSpecular: ThemeTokens.glassSpecular
    readonly property color glassShadow: ThemeTokens.glassShadow

    // Sistema Crimson Glass: foco, estados, movimiento y elevación.
    readonly property color focusRing: ThemeTokens.focusRing
    readonly property int focusRingWidth: ThemeTokens.focusRingWidth
    readonly property int focusRingGap: ThemeTokens.focusRingGap
    readonly property real disabledOpacity: ThemeTokens.disabledOpacity
    readonly property int easing: ThemeTokens.easingStandard
    readonly property int durationFast: ThemeTokens.durationFast
    readonly property int durationNormal: ThemeTokens.durationNormal
    readonly property int radiusPanel: ThemeTokens.radiusLg
    readonly property var elevation: ThemeTokens.elevation

    // Radios base (de ThemeTokens)
    readonly property int radiusWindowBase: ThemeTokens.radiusWindow
    readonly property int radiusCardBase: ThemeTokens.radiusCard
    readonly property int radiusTileBase: ThemeTokens.radiusTile
    readonly property int radiusControlBase: ThemeTokens.radiusControl

    // Qt parsea los colores de 8 dígitos como #AARRGGBB (no como #RRGGBBAA
    // de CSS): el prototipo web usaba 221618f0, aquí se reordena a f0221618.
    // Sin esto el fondo quedaba casi transparente y la ventana se veía negra.
    readonly property var c: dark ? ({
        winBgTop: ThemeTokens.tint("#f0221618"),
        winBgMid: ThemeTokens.tint("#f5100c0d"),
        winBgBottom: ThemeTokens.tint("#f0280a0e"),
        sidebar: Qt.rgba(0, 0, 0, 0.22),
        surface: Qt.rgba(1, 1, 1, 0.035),
        surfaceHover: Qt.rgba(1, 1, 1, 0.07),
        surfaceStrong: Qt.rgba(1, 1, 1, 0.09),
        border: Qt.rgba(1, 1, 1, 0.075),
        text: "#f4f1f1",
        textDim: "#a9a3a4",
        track: Qt.rgba(1, 1, 1, 0.14),
        field: Qt.rgba(1, 1, 1, 0.05),
        menuBg: Qt.rgba(0.039, 0.031, 0.031, 0.97),
        specular: Qt.rgba(1, 1, 1, ThemeTokens.glassSpecularAlpha),
        positive: ThemeTokens.statusPositive,
        warning: ThemeTokens.statusWarning,
        negative: ThemeTokens.statusNegative,
        info: ThemeTokens.statusInfo
    }) : ({
        winBgTop: ThemeTokens.tint("#f7faf6f6"),
        winBgMid: ThemeTokens.tint("#f7f0e8e9"),
        winBgBottom: ThemeTokens.tint("#f7e8e0e1"),
        sidebar: Qt.rgba(1, 1, 1, 0.55),
        surface: Qt.rgba(0, 0, 0, 0.035),
        surfaceHover: Qt.rgba(0, 0, 0, 0.07),
        surfaceStrong: Qt.rgba(0, 0, 0, 0.1),
        border: Qt.rgba(0, 0, 0, 0.09),
        text: "#1c1516",
        textDim: "#6b6264",
        track: Qt.rgba(0, 0, 0, 0.18),
        field: Qt.rgba(0, 0, 0, 0.045),
        menuBg: Qt.rgba(1, 1, 1, 0.98),
        specular: Qt.rgba(1, 1, 1, 0.7),
        positive: "#1E7F52",
        warning: "#9A5B00",
        negative: "#C62828",
        info: "#1F5FD1"
    })

    // Traslada un color diseñado sobre crimson al color de énfasis actual.
    function tint(c) { return ThemeTokens.tint(c) }

    property color _alphaScratch: "transparent"
    function alpha(colorSpec, factor) {
        // Mezcla un color con transparencia, como color-mix del prototipo.
        // Acepta strings ("#DC143C") o colores: la asignación a `property
        // color` hace la conversión y así .r/.g/.b siempre existen.
        _alphaScratch = colorSpec
        return Qt.rgba(_alphaScratch.r, _alphaScratch.g, _alphaScratch.b, factor)
    }

    // Exponer ThemeTokens directamente para acceso conveniente
    readonly property var tokens: ThemeTokens
}
