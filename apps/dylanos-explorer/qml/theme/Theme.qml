pragma Singleton
import QtQuick
import ThemeTokens

// Visual tokens measured from the DylanOS Crimson reference screenshot.
QtObject {
    // `QtObject` no tiene propiedad por defecto: un hijo declarativo
    // (SystemPalette { … }) es un error de compilación en Qt 6.8 y la app no
    // arrancaba en la ISO. Se declara como propiedad tipada.
    readonly property SystemPalette systemPalette: SystemPalette { colorGroup: SystemPalette.Active }
    readonly property bool dark: systemPalette.window.hsvValue < 0.5
    // surfaces
    readonly property color bgDeep: ThemeTokens.tint(dark ? "#0a0506" : "#f4f1f1")
    readonly property color surfaceTop: ThemeTokens.tint(dark ? "#1d1012" : "#ffffff")
    readonly property color surfaceBottom: ThemeTokens.tint(dark ? "#100809" : "#f7f5f5")
    readonly property color sidebar: ThemeTokens.tint(dark ? "#150b0d" : "#eeebeb")
    readonly property color popup: ThemeTokens.tint(dark ? "#1c1113" : "#ffffff")
    readonly property color card: dark ? Qt.rgba(1, 1, 1, 0.035) : Qt.rgba(0, 0, 0, 0.035)
    readonly property color cardHover: dark ? Qt.rgba(1, 1, 1, 0.065) : Qt.rgba(0, 0, 0, 0.065)
    readonly property color field: dark ? Qt.rgba(1, 1, 1, 0.045) : Qt.rgba(0, 0, 0, 0.045)
    readonly property color tableHeader: dark ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(0, 0, 0, 0.04)

    // lines
    readonly property color border: dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.12)
    readonly property color hairline: dark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.08)

    // text
    readonly property color text: ThemeTokens.tint(dark ? "#f4efef" : "#211a1b")
    readonly property color textDim: ThemeTokens.tint(dark ? "#b9acae" : "#655b5d")
    readonly property color textFaint: ThemeTokens.tint(dark ? "#857a7c" : "#827779")

    // brand: sigue el color de énfasis del sistema (Configuration →
    // Personalización). Los tonos crimson del diseño se trasladan con tint();
    // con el acento de fábrica quedan idénticos.
    readonly property color accent: ThemeTokens.accent
    readonly property color accentText: ThemeTokens.accentText
    readonly property color accentBright: ThemeTokens.tint("#FF4565")
    readonly property color accentLabel: ThemeTokens.tint("#FF7188")
    readonly property color accentDeep: ThemeTokens.tint("#A50F2E")
    readonly property color accentDark: ThemeTokens.tint("#690A1E")
    readonly property color selection: ThemeTokens.tintAlpha("#DC143C", 0.22)
    readonly property color selectionBorder: ThemeTokens.tintAlpha("#F2335A", 0.55)
    function tint(c) { return ThemeTokens.tint(c) }
    function tintAlpha(c, a) { return ThemeTokens.tintAlpha(c, a) }

    // status
    readonly property color danger: "#ff5a64"
    readonly property color success: "#3ecf6e"
    readonly property color warning: "#f2b84b"
    readonly property color info: "#6aa7ff"

    // metrics
    readonly property int radiusWindow: 22
    readonly property int radiusCard: 16
    readonly property int radiusControl: 10
    readonly property int radiusSmall: 8
    readonly property int sidebarWidth: 290
    readonly property int headerHeight: 76
    readonly property int pagePadding: 25
    readonly property int controlHeight: 38

    // type
    readonly property int fontBase: 14
    readonly property int fontSmall: 12
    readonly property int fontItem: 15
    readonly property int fontSection: 17
    readonly property int fontTitle: 22
}
