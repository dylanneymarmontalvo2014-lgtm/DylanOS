pragma Singleton
import QtQuick
import ThemeTokens

// Theme para DylanOS Workspace — usa ThemeTokens compartido.
QtObject {
    id: theme

    readonly property color accent: ThemeTokens.crimson
    readonly property color accentStrong: ThemeTokens.crimsonHover
    readonly property color accentPressed: ThemeTokens.crimsonPressed

    // Colores de ventana/superficie
    readonly property color windowBgDark: "#151519"
    readonly property color windowBgLight: "#f5f5f7"
    readonly property color windowBorderDark: "#2e2736"
    readonly property color windowBorderLight: "#d6d0d4"

    // Chrome / barra superior
    readonly property color chromeTopDark: "#28131e"
    readonly property color chromeBottomDark: "#141018"
    readonly property color chromeTopLight: "#faf7fa"
    readonly property color chromeBottomLight: "#eeedf3"

    // Botones semáforo
    readonly property color closeNormal: "#ff5f57"
    readonly property color closeHover: "#ff766d"
    readonly property color closeInner: "#4d0000"
    readonly property color minNormal: "#febc2e"
    readonly property color minHover: "#ffd066"
    readonly property color minInner: "#5b3d00"
    readonly property color maxNormal: "#28c840"
    readonly property color maxHover: "#48dc60"
    readonly property color maxInner: "#004d10"

    // Paleta
    readonly property color textDark: "#f5f5f7"
    readonly property color textLight: "#202024"
    readonly property color textMutedDark: "#aaa7b4"
    readonly property color textMutedLight: "#666373"
    readonly property color baseDark: "#202025"
    readonly property color baseLight: "#ffffff"
    readonly property color buttonDark: "#2b2b32"
    readonly property color buttonLight: "#ebebf0"
    readonly property color midDark: "#3c3b44"
    readonly property color midLight: "#dcdce4"
    readonly property color highlight: ThemeTokens.crimson
    // Texto sobre el acento: oscuro con acentos claros (ámbar, verde).
    readonly property color highlightText: ThemeTokens.accentText
    readonly property color placeholderDark: "#aaa7b4"
    readonly property color placeholderLight: "#666373"

    // Radios y espaciado (de ThemeTokens)
    readonly property int radiusWindow: ThemeTokens.radiusWindow
    readonly property int radiusCard: ThemeTokens.radiusCard
    readonly property int radiusControl: ThemeTokens.radiusControl
    readonly property int space1: ThemeTokens.space1
    readonly property int space2: ThemeTokens.space2
    readonly property int space3: ThemeTokens.space3
    readonly property int space4: ThemeTokens.space4

    // Tipografía
    readonly property string fontFamily: ThemeTokens.fontFamily
    readonly property int fontSizeDisplay: ThemeTokens.fontSizeDisplay
    readonly property int fontSizeTitle: ThemeTokens.fontSizeTitle
    readonly property int fontSizeBody: ThemeTokens.fontSizeBody
    readonly property int fontSizeCaption: ThemeTokens.fontSizeCaption

    // Movimiento
    readonly property int durationFast: ThemeTokens.durationFast
    readonly property int durationNormal: ThemeTokens.durationNormal

    // Traslada un color diseñado sobre crimson al color de énfasis actual.
    function tint(c) { return ThemeTokens.tint(c) }

    // Acceso directo a ThemeTokens para casos especiales
    readonly property var tokens: ThemeTokens
}