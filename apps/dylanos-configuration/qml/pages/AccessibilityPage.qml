import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Accesibilidad: controles reales aplicados al momento (kdeglobals, kwinrc,
// kaccessrc, kcminputrc) y el módulo nativo para el ajuste fino.
ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    property bool reduceMotion: false
    property bool zoom: false
    property bool stickyKeys: false
    property bool visibleBell: false
    property bool screenReader: false
    property string cursorTheme: "breeze_cursors"
    property int cursorSize: 24
    readonly property bool orcaInstalled: System.has("orca")

    readonly property var cursorSizes: [
        { label: "Normal", value: 24 },
        { label: "Grande", value: 36 },
        { label: "Muy grande", value: 48 },
        { label: "Enorme", value: 72 }
    ]

    function read() {
        const factor = System.configString("kdeglobals", "KDE", "AnimationDurationFactor")
        reduceMotion = factor !== "" && parseFloat(factor) === 0
        zoom = System.configBool("kwinrc", "Plugins", "zoomEnabled")
        stickyKeys = System.configBool("kaccessrc", "Keyboard", "StickyKeys")
        visibleBell = System.configBool("kaccessrc", "Bell", "VisibleBell")
        screenReader = System.configBool("kaccessrc", "ScreenReader", "Enabled")
        cursorTheme = System.configString("kcminputrc", "Mouse", "cursorTheme") || "breeze_cursors"
        const size = parseInt(System.configString("kcminputrc", "Mouse", "cursorSize"), 10)
        cursorSize = isNaN(size) ? 24 : size
    }
    function cursorLabel(size) {
        let best = cursorSizes[0]
        for (const s of cursorSizes)
            if (Math.abs(s.value - size) < Math.abs(best.value - size))
                best = s
        return best.label
    }
    function setAccess(group, key, value) {
        System.writeConfig("kaccessrc", group, key, value ? "true" : "false")
        System.reloadAccessibility()
        read()
    }

    Component.onCompleted: read()
    Connections {
        target: System
        function onTaskDone(tag, ok, output) {
            if (tag === "a11y:cursor") {
                toast.show(ok ? "Tamaño del cursor aplicado" : ("No se pudo cambiar el cursor: " + output))
                root.read()
            }
        }
    }

    Column {
        x: 32
        y: 4
        width: root.width - 64
        spacing: 16

        Text { text: "Visión"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "search"
                title: "Lupa de pantalla"
                desc: root.zoom ? "Meta + = acerca, Meta + − aleja y Meta + 0 restablece" : "Amplía cualquier zona de la pantalla con el teclado"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.zoom
                    onToggled: function (v) {
                        if (System.setKWinEffect("zoom", v))
                            toast.show(v ? "Lupa activada: usa Meta + = para acercar" : "Lupa desactivada")
                        root.read()
                    }
                }
            }
            RowItem {
                width: parent.width
                icon: "mouse"
                title: "Tamaño del puntero"
                DSegmented {
                    anchors.verticalCenter: parent.verticalCenter
                    value: root.cursorLabel(root.cursorSize)
                    options: root.cursorSizes.map(function (s) { return s.label })
                    onPicked: function (v) {
                        const size = root.cursorSizes.filter(function (s) { return s.label === v })[0].value
                        System.execAsync("a11y:cursor", "plasma-apply-cursortheme",
                                         [root.cursorTheme, "--size", String(size)])
                    }
                }
            }
            RowItem {
                width: parent.width
                icon: "type"
                title: "Tamaño del texto"
                desc: "Fuentes y escala de todo el sistema"
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Abrir fuentes"
                    onClicked: System.openKcm(["kcm_fonts"])
                }
            }
            RowItem {
                width: parent.width
                icon: "contrast"
                title: "Contraste alto"
                desc: "Elige un esquema de colores de alto contraste"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Abrir colores"
                    onClicked: System.openKcm(["kcm_colors"])
                }
            }
        }

        Text { text: "Movimiento y teclado"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "zap"
                title: "Reducir movimiento"
                desc: "Quita las animaciones de ventanas, menús y aplicaciones"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.reduceMotion
                    onToggled: function (v) {
                        if (v)
                            System.writeConfig("kdeglobals", "KDE", "AnimationDurationFactor", "0")
                        else
                            System.deleteConfig("kdeglobals", "KDE", "AnimationDurationFactor")
                        System.reconfigureKWin()
                        root.read()
                    }
                }
            }
            RowItem {
                width: parent.width
                icon: "keyboard"
                title: "Teclas especiales"
                desc: "Pulsa Mayús, Ctrl o Alt de una en una en lugar de a la vez"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.stickyKeys
                    onToggled: function (v) { root.setAccess("Keyboard", "StickyKeys", v) }
                }
            }
            RowItem {
                width: parent.width
                title: "Más opciones de teclado y ratón"
                desc: "Teclas lentas, de rebote y control del puntero con el teclado"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Abrir ajustes"
                    onClicked: System.openKcm(["kcm_access"])
                }
            }
        }

        Text { text: "Audio"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "bell"
                title: "Campana visual"
                desc: "Hace parpadear la pantalla cuando el sistema emite un pitido"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.visibleBell
                    onToggled: function (v) { root.setAccess("Bell", "VisibleBell", v) }
                }
            }
            RowItem {
                width: parent.width
                icon: "volume-2"
                title: "Lector de pantalla"
                desc: root.orcaInstalled ? "Orca lee en voz alta lo que hay en pantalla (Meta + Alt + S)"
                                         : "Orca no está instalado; puedes instalarlo desde DylanOS Store"
                last: true
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.orcaInstalled
                    on: root.screenReader
                    onToggled: function (v) {
                        root.setAccess("ScreenReader", "Enabled", v)
                        if (v)
                            System.launchDetached("orca", [])
                        else
                            System.launchDetached("orca", ["--quit"])
                    }
                }
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.orcaInstalled
                    text: "Buscar en Store"
                    icon: "download"
                    onClicked: System.launchDetached("dylanos-store", ["--search", "orca"])
                }
            }
        }
    }

    Toast { id: toast; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 70 }
}
