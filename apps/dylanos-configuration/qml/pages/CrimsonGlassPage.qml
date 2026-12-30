import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    property string tab: "Material"
    property var values: CrimsonGlass.settings
    property var caps: CrimsonGlass.capabilities
    property var active: CrimsonGlass.effectiveEffects

    readonly property var tokens: Theme.tokens
    readonly property bool narrow: width < 900
    readonly property int gutter: Theme.compact ? 16 : 32
    readonly property bool globalOn: Boolean(values.enabled) && Boolean(values.globalEffects)

    // Acentos de la familia Crimson (branding/colors/dylanos.conf).
    readonly property var accents: [
        { color: "#DC143C", name: "Crimson" },
        { color: "#E81740", name: "Escarlata" },
        { color: "#FF2A54", name: "Coral" },
        { color: "#AD0A2A", name: "Granate" }
    ]

    function sync() {
        values = CrimsonGlass.settings
        caps = CrimsonGlass.capabilities
        active = CrimsonGlass.effectiveEffects
    }
    function updateOption(key, value) {
        if (CrimsonGlass.setOption(key, value)) {
            sync()
            applyTimer.restart()
        }
    }
    function applyNow() {
        applyTimer.stop()
        CrimsonGlass.apply()
        sync()
    }
    function modeLabel(value) {
        if (value === "dark") return "Oscuro"
        if (value === "light") return "Claro"
        return "Automático"
    }
    function modeValue(label) {
        if (label === "Oscuro") return "dark"
        if (label === "Claro") return "light"
        return "automatic"
    }
    function accentName(color) {
        for (let i = 0; i < accents.length; ++i)
            if (accents[i].color === color) return accents[i].name
        return color
    }
    // Mismo umbral que CrimsonGlassService::reloadDesktop para los paneles.
    function plasmaMode(value) {
        if (value >= 55) return "translúcido"
        if (value >= 25) return "adaptativo"
        return "opaco"
    }
    function blurLevel(value) { return 1 + Math.round(value * 14 / 100) }
    function effectState(enabled, available) {
        if (!available) return "No disponible"
        return enabled ? "Activo" : "Desactivado"
    }
    function effectTone(enabled, available) {
        if (!available) return Theme.c.warning
        return enabled ? Theme.c.positive : Theme.c.textDim
    }
    function blurReason() {
        if (caps.softwareRendering) return "Renderizado por software: se usa material opaco"
        if (!caps.kwinAvailable) return "KWin no está disponible en esta sesión"
        if (!caps.blurAvailable) return "El efecto blur de KWin no está instalado"
        return active.blur ? "Efecto nativo de KWin activo" : "Desactivado por el perfil"
    }
    function animationReason() {
        if (caps.reducedMotion) return "Reducción de movimiento activa"
        if (!caps.animationsAvailable) return "El efecto de animación de KWin no está disponible"
        return active.animations ? "Transiciones del compositor activas" : "Desactivadas por el perfil"
    }

    Timer {
        id: applyTimer
        interval: 160
        repeat: false
        onTriggered: {
            CrimsonGlass.apply()
            root.sync()
        }
    }

    Connections {
        target: CrimsonGlass
        function onSettingsChanged() { root.sync() }
        function onCapabilitiesChanged() { root.sync() }
        function onEffectiveEffectsChanged() { root.sync() }
    }

    // Fila con deslizador y valor legible a la derecha.
    component SliderRow: RowItem {
        id: sliderRow
        property string key: ""
        property real minimum: 0
        property real maximum: 100
        property string valueText: root.values[key] + " %"
        Item {
            width: root.narrow ? 220 : 300
            height: 40
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12
                DSlider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.narrow ? 150 : 222
                    minimum: sliderRow.minimum
                    maximum: sliderRow.maximum
                    value: Number(root.values[sliderRow.key])
                    accessibleName: sliderRow.title
                    onMoved: function (value) { root.updateOption(sliderRow.key, value) }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 62
                    text: sliderRow.valueText
                    color: Theme.c.text
                    opacity: sliderRow.enabled ? 1.0 : Theme.disabledOpacity
                    font.pixelSize: root.tokens.fontSizeBody
                    font.weight: root.tokens.fontWeightMedium
                    font.features: { "tnum": 1 }
                    horizontalAlignment: Text.AlignRight
                }
            }
        }
    }

    // Fila con interruptor.
    component ToggleRow: RowItem {
        id: toggleRow
        property string key: ""
        DToggle {
            anchors.verticalCenter: parent.verticalCenter
            on: Boolean(root.values[toggleRow.key])
            accessibleName: toggleRow.title
            onToggled: function (value) { root.updateOption(toggleRow.key, value) }
        }
    }

    Column {
        x: root.gutter
        y: 4
        width: root.width - root.gutter * 2
        spacing: root.tokens.space4

        // ── Estado y vista previa ────────────────────────────────────────
        Rectangle {
            id: hero
            width: parent.width
            height: heroLayout.implicitHeight + 36
            radius: Theme.radiusPanel
            color: Theme.c.surface
            border.width: 1
            border.color: Theme.c.border

            Rectangle {
                x: hero.radius
                width: hero.width - hero.radius * 2
                y: 0
                height: 1
                color: Theme.c.specular
            }

            Grid {
                id: heroLayout
                x: 18
                y: 18
                width: parent.width - 36
                columns: root.narrow ? 1 : 2
                columnSpacing: 28
                rowSpacing: 20
                verticalItemAlignment: Grid.AlignVCenter

                GlassPreview {
                    width: root.narrow ? Math.min(560, heroLayout.width) : Math.min(470, heroLayout.width * 0.56)
                    height: width * 264 / 470
                    settings: root.values
                    effects: root.active
                }

                Column {
                    id: heroInfo
                    width: root.narrow ? heroLayout.width
                                       : heroLayout.width - heroLayout.columnSpacing - Math.min(470, heroLayout.width * 0.56)
                    spacing: root.tokens.space3

                    Text {
                        text: "Material del sistema"
                        color: Theme.c.textDim
                        font.pixelSize: root.tokens.fontSizeCaption
                        font.weight: root.tokens.fontWeightMedium
                        font.capitalization: Font.AllUppercase
                        font.letterSpacing: root.tokens.letterSpacingOverline
                    }
                    Text {
                        width: parent.width
                        text: "Crimson Glass"
                        color: Theme.c.text
                        font.pixelSize: root.tokens.fontSizeHeadline
                        font.weight: root.tokens.fontWeightStrong
                    }
                    Text {
                        width: parent.width
                        text: "Vidrio translúcido para la barra superior, el dock, los menús y el marco de las ventanas. KWin aporta el desenfoque; las aplicaciones que dibujan su propia ventana conservan su aspecto."
                        color: Theme.c.textDim
                        font.pixelSize: root.tokens.fontSizeBody
                        lineHeight: root.tokens.lineHeightBody
                        wrapMode: Text.WordWrap
                    }

                    Rectangle {
                        width: parent.width
                        height: 56
                        radius: Theme.radiusControl + 2
                        color: Theme.c.field
                        border.width: 1
                        border.color: Theme.c.border
                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            anchors.right: masterToggle.left
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Text {
                                text: root.values.enabled ? "Activado" : "Desactivado"
                                color: Theme.c.text
                                font.pixelSize: root.tokens.fontSizeLabel
                                font.weight: root.tokens.fontWeightMedium
                            }
                            Text {
                                width: parent.width
                                text: root.values.enabled ? "Se aplica al iniciar cada sesión"
                                                          : "El escritorio usa el material opaco"
                                color: Theme.c.textDim
                                font.pixelSize: root.tokens.fontSizeCaption + 1
                                elide: Text.ElideRight
                            }
                        }
                        DToggle {
                            id: masterToggle
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            on: Boolean(root.values.enabled)
                            accessibleName: "Activar Crimson Glass"
                            onToggled: function (value) { root.updateOption("enabled", value) }
                        }
                    }

                    Flow {
                        width: parent.width
                        spacing: 6
                        BadgePill {
                            dot: true
                            text: "Desenfoque · " + root.effectState(root.active.blur, root.caps.blurAvailable).toLowerCase()
                            tone: root.effectTone(root.active.blur, root.caps.blurAvailable)
                        }
                        BadgePill {
                            dot: true
                            text: "Movimiento · " + root.effectState(root.active.animations, root.caps.animationsAvailable).toLowerCase()
                            tone: root.effectTone(root.active.animations, root.caps.animationsAvailable)
                        }
                        BadgePill {
                            dot: true
                            text: !root.active.enabled ? "Material opaco"
                                  : root.active.lowPowerApplied ? "Degradación segura" : "Perfil completo"
                            tone: !root.active.enabled ? Theme.c.textDim
                                  : root.active.lowPowerApplied ? Theme.c.warning : Theme.c.positive
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 12
                        ActionButton {
                            id: applyButton
                            text: "Aplicar ahora"
                            icon: "refresh-cw"
                            variant: "primary"
                            onClicked: root.applyNow()
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - applyButton.width - parent.spacing
                            text: applyTimer.running ? "Aplicando cambios…" : CrimsonGlass.lastMessage
                            color: Theme.c.textDim
                            font.pixelSize: root.tokens.fontSizeCaption + 1
                            elide: Text.ElideRight
                            Accessible.role: Accessible.StaticText
                            Accessible.name: text
                        }
                    }
                }
            }
        }

        TabsBar {
            width: parent.width
            value: root.tab
            tabs: ["Material", "Efectos", "Compatibilidad"]
            onPicked: function (value) { root.tab = value }
        }

        // ── Material ─────────────────────────────────────────────────────
        Column {
            visible: root.tab === "Material"
            width: parent.width
            spacing: root.tokens.space4

            SectionTitle { text: "Material" }
            GroupBox {
                width: parent.width
                SliderRow {
                    key: "glassIntensity"
                    title: "Intensidad del cristal"
                    desc: "Cuánto deja ver el fondo el material en todas las superficies"
                    enabled: root.globalOn
                }
                SliderRow {
                    key: "transparency"
                    title: "Transparencia"
                    desc: "Opacidad base de diálogos, ventanas inactivas y en movimiento"
                    enabled: root.globalOn
                }
                SliderRow {
                    key: "blur"
                    title: "Desenfoque"
                    desc: root.caps.blurAvailable ? "Fuerza del desenfoque de KWin detrás del vidrio"
                                                  : root.blurReason()
                    valueText: "Nivel " + root.blurLevel(Number(root.values.blur))
                    enabled: root.globalOn && Boolean(root.caps.blurAvailable)
                }
                SliderRow {
                    key: "reflections"
                    title: "Reflejos y bordes"
                    desc: "Línea especular, filos de las superficies y grano del desenfoque"
                    enabled: root.globalOn
                }
                SliderRow {
                    key: "shadows"
                    title: "Sombras"
                    desc: "Sombra de contacto bajo paneles y menús"
                    enabled: root.globalOn
                    last: true
                }
            }

            SectionTitle { text: "Forma" }
            GroupBox {
                width: parent.width
                SliderRow {
                    key: "cornerRadius"
                    title: "Radio de las esquinas"
                    desc: "Menús y diálogos de Plasma; las ventanas mantienen su marco"
                    maximum: 36
                    valueText: root.values.cornerRadius + " px"
                    enabled: root.globalOn
                    last: true
                }
            }

            SectionTitle { text: "Identidad" }
            GroupBox {
                width: parent.width
                RowItem {
                    title: "Modo de color"
                    desc: "Automático sigue el esquema actual del sistema"
                    DSegmented {
                        anchors.verticalCenter: parent.verticalCenter
                        value: root.modeLabel(root.values.mode)
                        options: ["Automático", "Oscuro", "Claro"]
                        onPicked: function (value) { root.updateOption("mode", root.modeValue(value)) }
                    }
                }
                RowItem {
                    title: "Color de énfasis"
                    desc: root.accentName(root.values.accent) + " · estados activos, foco y acciones principales"
                    last: true
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10
                        Repeater {
                            model: root.accents
                            delegate: Rectangle {
                                id: swatch
                                required property var modelData
                                readonly property bool selected: root.values.accent === modelData.color
                                width: 30
                                height: 30
                                radius: 15
                                color: modelData.color
                                border.width: selected ? 2 : 1
                                border.color: selected ? Theme.c.text : Qt.rgba(1, 1, 1, 0.18)
                                scale: swatchMouse.containsMouse && !selected ? 1.08 : 1.0
                                activeFocusOnTab: true
                                Keys.onSpacePressed: root.updateOption("accent", modelData.color)
                                Keys.onReturnPressed: root.updateOption("accent", modelData.color)
                                Accessible.role: Accessible.RadioButton
                                Accessible.name: modelData.name
                                Accessible.checked: selected
                                Behavior on scale { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }

                                LucideIcon {
                                    anchors.centerIn: parent
                                    visible: swatch.selected
                                    name: "check"
                                    color: "#FFFFFF"
                                    size: 15
                                }
                                FocusRing {}
                                MouseArea {
                                    id: swatchMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.updateOption("accent", swatch.modelData.color)
                                }
                                ToolTip.visible: swatchMouse.containsMouse
                                ToolTip.delay: 500
                                ToolTip.text: modelData.name
                            }
                        }
                    }
                }
            }
        }

        // ── Efectos ──────────────────────────────────────────────────────
        Column {
            visible: root.tab === "Efectos"
            width: parent.width
            spacing: root.tokens.space4

            SectionTitle { text: "Capas del escritorio" }
            GroupBox {
                width: parent.width
                SliderRow {
                    key: "panelTransparency"
                    title: "Barra superior"
                    desc: "Transparencia del panel · modo " + root.plasmaMode(Number(root.values.panelTransparency))
                    enabled: root.globalOn
                }
                SliderRow {
                    key: "dockTransparency"
                    title: "Dock"
                    desc: "Transparencia del dock · modo " + root.plasmaMode(Number(root.values.dockTransparency))
                    enabled: root.globalOn
                }
                SliderRow {
                    key: "menuTransparency"
                    title: "Menús y diálogos"
                    desc: "Ventanas emergentes de Plasma y menús de aplicaciones"
                    enabled: root.globalOn
                    last: true
                }
            }

            SectionTitle { text: "Movimiento" }
            GroupBox {
                width: parent.width
                ToggleRow {
                    key: "animations"
                    title: "Animaciones y transiciones"
                    desc: root.caps.animationsAvailable && !root.caps.reducedMotion
                          ? "Apertura de ventanas y menús emergentes" : root.animationReason()
                    enabled: root.globalOn && Boolean(root.caps.animationsAvailable)
                }
                SliderRow {
                    key: "animationDuration"
                    title: "Duración"
                    desc: "Tiempo de cada transición del compositor"
                    minimum: 60
                    maximum: 500
                    valueText: root.values.animationDuration + " ms"
                    enabled: root.globalOn && Boolean(root.values.animations) && Boolean(root.caps.animationsAvailable)
                    last: true
                }
            }

            SectionTitle { text: "Compositor" }
            GroupBox {
                width: parent.width
                ToggleRow {
                    key: "globalEffects"
                    title: "Efectos globales"
                    desc: "Aplica el perfil al escritorio y a las ventanas"
                    enabled: Boolean(root.values.enabled)
                }
                ToggleRow {
                    key: "windowEffects"
                    title: "Efectos de ventanas"
                    desc: "Decoración, menús, diálogos y ventanas inactivas"
                    enabled: root.globalOn
                }
                ToggleRow {
                    key: "backgroundBlur"
                    title: "Desenfoque de fondo"
                    desc: root.caps.blurAvailable ? "Solo en superficies compatibles con KWin" : root.blurReason()
                    enabled: root.globalOn && Boolean(root.caps.blurAvailable)
                }
                ToggleRow {
                    key: "additionalEffects"
                    title: "Efectos visuales adicionales"
                    desc: "Contraste del compositor cuando está disponible"
                    enabled: root.globalOn
                }
                ToggleRow {
                    key: "lowPower"
                    title: "Modo de bajo consumo gráfico"
                    desc: "Desactiva desenfoque, contraste y movimiento costoso"
                    enabled: root.globalOn
                    last: true
                }
            }
        }

        // ── Compatibilidad ───────────────────────────────────────────────
        Column {
            visible: root.tab === "Compatibilidad"
            width: parent.width
            spacing: root.tokens.space4

            SectionTitle { text: "Entorno detectado" }
            GroupBox {
                width: parent.width
                RowItem {
                    title: "Sesión gráfica"
                    desc: root.caps.sessionType === "wayland" ? "Wayland: desenfoque por ventana cuando la aplicación lo declara"
                                                              : "X11: desenfoque en las superficies que gestiona KWin"
                    BadgePill { anchors.verticalCenter: parent.verticalCenter; text: root.caps.sessionType || "—"; tone: Theme.c.textDim }
                }
                RowItem {
                    title: "Compositor"
                    desc: root.caps.backend || ""
                    BadgePill {
                        anchors.verticalCenter: parent.verticalCenter
                        dot: true
                        text: root.caps.compositor || "—"
                        tone: root.caps.kwinAvailable ? Theme.c.positive : Theme.c.warning
                    }
                }
                RowItem {
                    title: "Desenfoque"
                    desc: root.blurReason()
                    BadgePill {
                        anchors.verticalCenter: parent.verticalCenter
                        dot: true
                        text: root.effectState(root.active.blur, root.caps.blurAvailable)
                        tone: root.effectTone(root.active.blur, root.caps.blurAvailable)
                    }
                }
                RowItem {
                    title: "Animaciones"
                    desc: root.animationReason()
                    last: true
                    BadgePill {
                        anchors.verticalCenter: parent.verticalCenter
                        dot: true
                        text: root.effectState(root.active.animations, root.caps.animationsAvailable)
                        tone: root.effectTone(root.active.animations, root.caps.animationsAvailable)
                    }
                }
            }

            SectionTitle { text: "Mantenimiento" }
            GroupBox {
                width: parent.width
                ToggleRow {
                    key: "autoDetect"
                    title: "Detección automática"
                    desc: "Adapta el perfil al backend y al hardware antes de aplicar"
                }
                RowItem {
                    title: "Volver a detectar capacidades"
                    desc: "Útil tras cambiar de controlador gráfico o de sesión"
                    ActionButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Detectar de nuevo"
                        icon: "refresh-cw"
                        onClicked: {
                            CrimsonGlass.detectCapabilities()
                            root.sync()
                        }
                    }
                }
                RowItem {
                    title: "Valores predeterminados"
                    desc: "Devuelve el material y los efectos al perfil de fábrica"
                    ActionButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Restaurar valores"
                        icon: "rotate-ccw"
                        onClicked: {
                            CrimsonGlass.resetDefaults()
                            root.applyNow()
                        }
                    }
                }
                RowItem {
                    title: "Configuración anterior"
                    desc: "Desactiva Crimson Glass y recupera solo las claves que modificó"
                    last: true
                    ActionButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Recuperar configuración"
                        variant: "danger"
                        onClicked: restoreDialog.open()
                    }
                }
            }
        }

        Item { width: 1; height: 24 }
    }

    Dlg {
        id: restoreDialog
        title: "¿Recuperar la configuración anterior?"
        Text {
            width: parent.width
            text: "Crimson Glass se desactivará y KWin, Plasma, el esquema de color y GTK volverán a los valores que tenían antes de aplicarlo. Tus otros ajustes no cambian."
            color: Theme.c.textDim
            font.pixelSize: root.tokens.fontSizeBody
            lineHeight: root.tokens.lineHeightBody
            wrapMode: Text.WordWrap
        }
        actions: [
            ActionButton {
                text: "Cancelar"
                onClicked: restoreDialog.close()
            },
            ActionButton {
                text: "Recuperar"
                variant: "danger"
                onClicked: {
                    restoreDialog.close()
                    CrimsonGlass.setOption("enabled", false)
                    CrimsonGlass.restorePrevious()
                    root.sync()
                }
            }
        ]
    }
}
