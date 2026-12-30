pragma Singleton
import QtQuick
import ThemeTokens

// Theme para DylanOS Spotlight — usa ThemeTokens compartido.
QtObject {
    id: theme

    readonly property color accent: ThemeTokens.crimson
    readonly property color accentStrong: ThemeTokens.crimsonHover
    readonly property color accentPressed: ThemeTokens.crimsonPressed

    // Colores de ventana/superficie
    readonly property color cardDark: "#f00e0d11"
    readonly property color cardLight: "#f7f5f5f6"
    // Siguen el color de énfasis del sistema (ThemeTokens lee dylanosAccent).
    readonly property color border: ThemeTokens.tint("#44DC143C")
    readonly property color highlight: ThemeTokens.accent
    readonly property color accentText: ThemeTokens.accentText

    // Texto
    readonly property color textPrimaryDark: "#f5f5f5"
    readonly property color textPrimaryLight: "#211a1b"
    readonly property color textSecondaryDark: "#8a8694"
    readonly property color textSecondaryLight: "#81787a"

    // Paneles
    readonly property color panelDark: "#f00e0d11"
    readonly property color panelLight: "#f1eded"
    readonly property color surfaceDark: "#f00e0d11"
    readonly property color surfaceLight: "#f5f5f6"

    // Bordes
    readonly property color borderDark: "#44ffffff"
    readonly property color borderLight: "#24000000"
    readonly property color borderStrongDark: "#30ffffff"
    readonly property color borderStrongLight: "#24000000"

    // Radios y espaciado (de ThemeTokens)
    readonly property int radiusWindow: ThemeTokens.radiusWindow
    readonly property int radiusCard: ThemeTokens.radiusCard
    readonly property int radiusControl: ThemeTokens.radiusControl
    readonly property int radiusSmall: 6
    readonly property int radiusMedium: 10
    readonly property int radiusLarge: 12
    readonly property int radiusXLarge: 18

    // Tipografía
    readonly property string fontFamily: ThemeTokens.fontFamily
    readonly property int fontSizeDisplay: ThemeTokens.fontSizeDisplay
    readonly property int fontSizeTitle: ThemeTokens.fontSizeTitle
    readonly property int fontSizeBody: ThemeTokens.fontSizeBody
    readonly property int fontSizeCaption: ThemeTokens.fontSizeCaption

    // Movimiento
    readonly property int durationFast: ThemeTokens.durationFast
    readonly property int durationNormal: ThemeTokens.durationNormal

    // Acceso directo a ThemeTokens para casos especiales
    readonly property var tokens: ThemeTokens
}