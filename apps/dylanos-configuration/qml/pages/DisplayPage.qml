import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Pantalla: brillo real (powerdevil), luz nocturna (kwinrc [NightColor]) y
// resolución, frecuencia, escala y orientación de cada monitor con
// kscreen-doctor (libkscreen, el mismo motor que el módulo de KDE). Cada
// cambio de modo pide confirmación y se revierte solo a los 15 s.
ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    readonly property bool brightnessOk: System.brightnessAvailable
    readonly property bool kscreen: System.has("kscreen-doctor")
    readonly property bool wayland: System.env("XDG_SESSION_TYPE") === "wayland"
    property var outputs: []
    property bool loaded: false
    property string fallbackMode: "—"

    property bool nightActive: false
    property string nightMode: "Constant"
    property int nightTemp: 4500

    readonly property var scales: wayland ? [1, 1.25, 1.5, 1.75, 2, 2.5, 3] : [1, 2]
    readonly property var rotations: [
        { label: "Horizontal", value: "none", code: 1 },
        { label: "Vertical (izquierda)", value: "left", code: 2 },
        { label: "Vertical (derecha)", value: "right", code: 8 },
        { label: "Horizontal invertida", value: "inverted", code: 4 }
    ]

    function refresh() {
        if (kscreen) {
            System.execAsync("display:json", "kscreen-doctor", ["-j"])
        } else {
            const out = System.exec("xrandr", ["--current"])
            const star = /(\d+x\d+)\s+\d+\.\d+\*/.exec(out)
            fallbackMode = star ? star[1].replace("x", " × ") : "—"
            loaded = true
        }
    }
    function readNight() {
        nightActive = System.configBool("kwinrc", "NightColor", "Active")
        nightMode = System.configString("kwinrc", "NightColor", "Mode") || "Automatic"
        const t = parseInt(System.configString("kwinrc", "NightColor", "NightTemperature"), 10)
        nightTemp = isNaN(t) ? 4500 : t
    }
    function setNight(key, value) {
        System.writeConfig("kwinrc", "NightColor", key, value)
        System.reconfigureKWin()
        readNight()
    }

    Component.onCompleted: {
        readNight()
        refresh()
    }
    Connections {
        target: System
        function onTaskDone(tag, ok, output) {
            if (tag === "display:json") {
                root.loaded = true
                if (!ok)
                    return
                try {
                    const doc = JSON.parse(output.substring(output.indexOf("{")))
                    root.outputs = (doc.outputs || []).filter(function (o) { return o.connected && o.enabled })
                } catch (e) {
                    root.outputs = []
                }
            } else if (tag === "display:apply" || tag === "display:revert") {
                if (!ok)
                    toast.show("No se pudo aplicar: " + output)
                root.refresh()
            }
        }
    }

    // ---- Modos de un monitor ----
    function currentMode(o) {
        for (const m of (o.modes || []))
            if (String(m.id) === String(o.currentModeId))
                return m
        return null
    }
    function sizeLabel(m) { return m ? m.size.width + " × " + m.size.height : "—" }
    function rateLabel(m) { return m ? Math.round(m.refreshRate) + " Hz" : "—" }
    function sizes(o) {
        const seen = {}
        const list = []
        for (const m of (o.modes || [])) {
            const k = sizeLabel(m)
            if (!seen[k]) {
                seen[k] = true
                list.push(m)
            }
        }
        list.sort(function (a, b) { return b.size.width * b.size.height - a.size.width * a.size.height })
        return list.map(sizeLabel)
    }
    function modesFor(o, label) {
        return (o.modes || []).filter(function (m) { return sizeLabel(m) === label })
                              .sort(function (a, b) { return b.refreshRate - a.refreshRate })
    }
    function rates(o) {
        const seen = {}
        return modesFor(o, sizeLabel(currentMode(o))).map(rateLabel).filter(function (r) {
            if (seen[r]) return false
            seen[r] = true
            return true
        })
    }
    function scaleLabel(s) { return Math.round(s * 100) + " %" }
    function rotationLabel(code) {
        for (const r of rotations)
            if (r.code === code)
                return r.label
        return rotations[0].label
    }
    function rotationValue(code) {
        for (const r of rotations)
            if (r.code === code)
                return r.value
        return "none"
    }
    function outputTitle(o) {
        const n = (o.name || "").toUpperCase()
        if (n.startsWith("EDP") || n.startsWith("LVDS") || n.startsWith("DSI"))
            return "Pantalla integrada"
        return "Monitor " + (o.name || "")
    }

    // Aplica y abre la confirmación; la reversión deja el monitor como estaba.
    function apply(o, setting, value) {
        const cur = currentMode(o)
        const prefix = "output." + o.name + "."
        const revert = [prefix + "mode." + (cur ? cur.id : o.currentModeId),
                        prefix + "scale." + o.scale,
                        prefix + "rotation." + rotationValue(o.rotation)]
        confirmDialog.revertArgs = revert
        System.execAsync("display:apply", "kscreen-doctor", [prefix + setting + "." + value])
        confirmDialog.start()
    }

    Column {
        x: 32
        y: 4
        width: root.width - 64
        spacing: 16

        Text { text: "Brillo y color"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "sun"
                title: "Brillo"
                desc: root.brightnessOk ? "Pantalla integrada" : "Este equipo no expone control de brillo"
                DSlider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 300
                    showValue: root.brightnessOk
                    enabled: root.brightnessOk
                    minimum: 0
                    maximum: System.maxBrightness || 100
                    value: System.brightness
                    onMoved: function (v) { System.brightness = v }
                }
            }
            RowItem {
                width: parent.width
                icon: "moon"
                iconColor: root.nightActive ? "#e8702a" : Theme.accent
                title: "Luz nocturna"
                desc: root.nightActive ? (root.nightMode === "Constant" ? "Siempre activa" : "Del atardecer al amanecer")
                                       : "Reduce la luz azul para descansar la vista"
                DSelect {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.nightActive
                    menuWidth: 220
                    value: root.nightMode === "Constant" ? "Siempre activa" : "Atardecer a amanecer"
                    options: ["Atardecer a amanecer", "Siempre activa"]
                    onPicked: function (v) { root.setNight("Mode", v === "Siempre activa" ? "Constant" : "Automatic") }
                }
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.nightActive
                    onToggled: function (v) { root.setNight("Active", v ? "true" : "false") }
                }
            }
            RowItem {
                width: parent.width
                visible: root.nightActive
                title: "Calidez nocturna"
                desc: "Más a la izquierda, más cálida"
                DSlider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 300
                    showValue: true
                    minimum: 2500
                    maximum: 6000
                    value: root.nightTemp
                    format: function (v) { return Math.round(v / 100) * 100 + " K" }
                    onReleased: function (v) { root.setNight("NightTemperature", String(Math.round(v / 100) * 100)) }
                }
            }
            RowItem {
                width: parent.width
                title: "Horario y ubicación de la luz nocturna"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Más opciones"
                    onClicked: System.openKcm(["kcm_nightlight", "kcm_nightcolor"])
                }
            }
        }

        // ---- Monitores (kscreen-doctor) ----
        Repeater {
            model: root.outputs
            delegate: Column {
                id: outputCol
                required property var modelData
                width: parent.width
                spacing: 16

                Row {
                    spacing: 10
                    Text { text: root.outputTitle(outputCol.modelData); font.pixelSize: 18; color: Theme.c.text }
                    BadgePill {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.outputs.length > 1 && outputCol.modelData.priority === 1
                        text: "Principal"
                    }
                }

                GroupBox {
                    width: parent.width
                    RowItem {
                        width: parent.width
                        icon: "monitor"
                        title: "Resolución"
                        desc: root.currentMode(outputCol.modelData) && (outputCol.modelData.preferredModes || []).indexOf(String(outputCol.modelData.currentModeId)) >= 0
                              ? "Recomendada" : ""
                        DSelect {
                            anchors.verticalCenter: parent.verticalCenter
                            menuWidth: 200
                            value: root.sizeLabel(root.currentMode(outputCol.modelData))
                            options: root.sizes(outputCol.modelData)
                            onPicked: function (v) {
                                const best = root.modesFor(outputCol.modelData, v)[0]
                                if (best)
                                    root.apply(outputCol.modelData, "mode", best.id)
                            }
                        }
                    }
                    RowItem {
                        width: parent.width
                        title: "Frecuencia de actualización"
                        DSelect {
                            anchors.verticalCenter: parent.verticalCenter
                            menuWidth: 200
                            value: root.rateLabel(root.currentMode(outputCol.modelData))
                            options: root.rates(outputCol.modelData)
                            onPicked: function (v) {
                                const modes = root.modesFor(outputCol.modelData, root.sizeLabel(root.currentMode(outputCol.modelData)))
                                for (const m of modes)
                                    if (root.rateLabel(m) === v)
                                        return root.apply(outputCol.modelData, "mode", m.id)
                            }
                        }
                    }
                    RowItem {
                        width: parent.width
                        title: "Escala"
                        desc: root.wayland ? "Tamaño de textos, ventanas y paneles" : "En X11 solo hay escalas enteras"
                        DSelect {
                            anchors.verticalCenter: parent.verticalCenter
                            menuWidth: 200
                            value: root.scaleLabel(outputCol.modelData.scale || 1)
                            options: root.scales.map(root.scaleLabel)
                            onPicked: function (v) {
                                const s = root.scales.filter(function (x) { return root.scaleLabel(x) === v })[0]
                                root.apply(outputCol.modelData, "scale", s)
                            }
                        }
                    }
                    RowItem {
                        width: parent.width
                        title: "Orientación"
                        last: true
                        DSelect {
                            anchors.verticalCenter: parent.verticalCenter
                            menuWidth: 200
                            value: root.rotationLabel(outputCol.modelData.rotation)
                            options: root.rotations.map(function (r) { return r.label })
                            onPicked: function (v) {
                                const r = root.rotations.filter(function (x) { return x.label === v })[0]
                                root.apply(outputCol.modelData, "rotation", r.value)
                            }
                        }
                    }
                }
            }
        }

        Text {
            visible: root.outputs.length === 0
            text: "Monitor"
            font.pixelSize: 18
            color: Theme.c.text
        }
        GroupBox {
            visible: root.outputs.length === 0
            width: parent.width
            RowItem {
                width: parent.width
                icon: "monitor"
                title: "Resolución actual"
                desc: !root.loaded ? "Detectando pantallas…"
                      : root.kscreen ? "No se pudo leer la configuración de pantallas de esta sesión"
                                     : "Detectada del servidor gráfico"
                last: true
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.kscreen
                    text: root.fallbackMode
                    font.pixelSize: 14
                    color: Theme.c.textDim
                }
            }
        }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                title: "Disposición de varios monitores"
                desc: "Posición relativa, duplicar pantallas y pantalla principal"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Abrir pantallas"
                    onClicked: System.openKcm(["kcm_kscreen"])
                }
            }
        }
    }

    Dlg {
        id: confirmDialog
        property var revertArgs: []
        property int remaining: 15
        function start() {
            remaining = 15
            open()
            countdown.restart()
        }
        function revert() {
            countdown.stop()
            close()
            System.execAsync("display:revert", "kscreen-doctor", revertArgs)
        }
        closePolicy: Popup.NoAutoClose
        title: "¿Mantener esta configuración?"
        Text {
            width: parent.width
            text: "Si no confirmas, la pantalla volverá a la configuración anterior en " + confirmDialog.remaining + " s."
            font.pixelSize: 14
            color: Theme.c.textDim
            wrapMode: Text.WordWrap
        }
        Timer {
            id: countdown
            interval: 1000
            repeat: true
            onTriggered: {
                confirmDialog.remaining -= 1
                if (confirmDialog.remaining <= 0)
                    confirmDialog.revert()
            }
        }
        actions: [
            ActionButton {
                text: "Revertir"
                onClicked: confirmDialog.revert()
            },
            ActionButton {
                text: "Mantener"
                variant: "primary"
                onClicked: {
                    countdown.stop()
                    confirmDialog.close()
                    toast.show("Configuración de pantalla guardada")
                }
            }
        ]
    }

    Toast { id: toast; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 70 }
}
