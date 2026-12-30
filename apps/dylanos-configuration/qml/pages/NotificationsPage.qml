import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Notificaciones: preferencias reales de plasmanotifyrc, las mismas claves
// que lee el NotificationManager de Plasma. Se escriben con --notify, así
// que plasmashell las aplica al momento (igual que el Centro de Control).
ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    property string dndUntil: ""
    property bool dndActive: false
    property var prefs: ({})

    readonly property var positions: [
        { label: "Junto a la bandeja", value: "0" },
        { label: "Arriba a la izquierda", value: "1" },
        { label: "Arriba en el centro", value: "2" },
        { label: "Arriba a la derecha", value: "3" },
        { label: "Abajo a la izquierda", value: "4" },
        { label: "Abajo en el centro", value: "5" },
        { label: "Abajo a la derecha", value: "6" }
    ]
    readonly property var durations: [
        { label: "5 segundos", value: "5000" },
        { label: "10 segundos", value: "10000" },
        { label: "30 segundos", value: "30000" }
    ]

    function labelFor(list, value, fallback) {
        for (const e of list)
            if (e.value === value)
                return e.label
        return fallback
    }
    function valueFor(list, label) {
        for (const e of list)
            if (e.label === label)
                return e.value
        return ""
    }

    function read() {
        const get = function (group, key) { return System.configString("plasmanotifyrc", group, key) }
        prefs = {
            position: get("Notifications", "PopupPosition") || "0",
            timeout: get("Notifications", "PopupTimeout") || "5000",
            lowPopups: get("Notifications", "LowPriorityPopups") !== "false",
            lowHistory: get("Notifications", "LowPriorityHistory") === "true",
            criticalDnd: get("Notifications", "CriticalInDndMode") !== "false",
            mirrored: get("DoNotDisturb", "WhenScreensMirrored") !== "false",
            soundsMuted: get("DoNotDisturb", "NotificationSoundsMuted") === "true",
            jobsPanel: get("Jobs", "InTaskManager") !== "false",
            jobsPopup: get("Jobs", "InNotifications") !== "false",
            badges: get("Badges", "InTaskManager") !== "false"
        }
        // [DoNotDisturb] Until = "aaaa,m,d,h,min,s" (QDateTime en KConfig).
        const raw = get("DoNotDisturb", "Until")
        const n = raw.split(",").map(function (x) { return parseInt(x, 10) })
        if (n.length >= 5 && !n.some(isNaN)) {
            const until = new Date(n[0], n[1] - 1, n[2], n[3], n[4], n[5] || 0)
            dndActive = until.getTime() > Date.now()
            dndUntil = dndActive ? Qt.formatDateTime(until, until.toDateString() === new Date().toDateString()
                                                             ? "hh:mm" : "dddd hh:mm") : ""
        } else {
            dndActive = false
            dndUntil = ""
        }
    }
    function set(group, key, value) {
        System.writeConfig("plasmanotifyrc", group, key, value)
        read()
    }
    function setDnd(mode) {
        if (mode === "off") {
            System.deleteConfig("plasmanotifyrc", "DoNotDisturb", "Until")
        } else {
            const d = new Date()
            if (mode === "1h") d.setHours(d.getHours() + 1)
            else if (mode === "4h") d.setHours(d.getHours() + 4)
            else { d.setDate(d.getDate() + 1); d.setHours(8, 0, 0, 0) }
            const v = [d.getFullYear(), d.getMonth() + 1, d.getDate(), d.getHours(), d.getMinutes(), d.getSeconds()].join(",")
            System.writeConfig("plasmanotifyrc", "DoNotDisturb", "Until", v)
        }
        read()
    }

    Component.onCompleted: read()
    Timer {
        // El periodo de No molestar caduca solo: se refleja sin reabrir la página.
        interval: 30000
        running: root.dndActive
        repeat: true
        onTriggered: root.read()
    }

    Column {
        x: 32
        y: 4
        width: root.width - 64
        spacing: 16

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "moon"
                iconColor: root.dndActive ? "#7b4fe0" : Theme.accent
                title: "No molestar"
                desc: root.dndActive ? "Activo hasta las " + root.dndUntil + ": los avisos se guardan sin mostrarse"
                                     : "Silencia banners y sonidos durante un tiempo"
                DSegmented {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.dndActive
                    value: ""
                    options: ["1 hora", "4 horas", "Hasta mañana"]
                    onPicked: function (v) {
                        root.setDnd(v === "1 hora" ? "1h" : v === "4 horas" ? "4h" : "manana")
                        toast.show("No molestar activado")
                    }
                }
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.dndActive
                    text: "Desactivar"
                    variant: "primary"
                    onClicked: {
                        root.setDnd("off")
                        toast.show("No molestar desactivado")
                    }
                }
            }
            RowItem {
                width: parent.width
                title: "Activar al duplicar pantallas"
                desc: "Útil al presentar o compartir la pantalla"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.prefs.mirrored === true
                    onToggled: function (v) { root.set("DoNotDisturb", "WhenScreensMirrored", v ? "true" : "false") }
                }
            }
            RowItem {
                width: parent.width
                title: "Mostrar avisos críticos en No molestar"
                desc: "Batería baja, errores del sistema y similares"
                last: true
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.prefs.criticalDnd === true
                    onToggled: function (v) { root.set("Notifications", "CriticalInDndMode", v ? "true" : "false") }
                }
            }
        }

        Text { text: "Avisos emergentes"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "bell"
                title: "Posición"
                DSelect {
                    anchors.verticalCenter: parent.verticalCenter
                    menuWidth: 230
                    value: root.labelFor(root.positions, root.prefs.position, "Junto a la bandeja")
                    options: root.positions.map(function (p) { return p.label })
                    onPicked: function (v) { root.set("Notifications", "PopupPosition", root.valueFor(root.positions, v)) }
                }
            }
            RowItem {
                width: parent.width
                title: "Ocultar tras"
                desc: "Los avisos con acciones pendientes siguen en el historial"
                DSelect {
                    anchors.verticalCenter: parent.verticalCenter
                    menuWidth: 160
                    value: root.labelFor(root.durations, root.prefs.timeout, Math.round(parseInt(root.prefs.timeout || "5000", 10) / 1000) + " segundos")
                    options: root.durations.map(function (p) { return p.label })
                    onPicked: function (v) { root.set("Notifications", "PopupTimeout", root.valueFor(root.durations, v)) }
                }
            }
            RowItem {
                width: parent.width
                title: "Reproducir sonidos"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.prefs.soundsMuted !== true
                    onToggled: function (v) { root.set("DoNotDisturb", "NotificationSoundsMuted", v ? "false" : "true") }
                }
            }
            RowItem {
                width: parent.width
                title: "Mostrar avisos de baja prioridad"
                desc: "Por ejemplo, reproducción de música o cambios de estado"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.prefs.lowPopups === true
                    onToggled: function (v) { root.set("Notifications", "LowPriorityPopups", v ? "true" : "false") }
                }
            }
            RowItem {
                width: parent.width
                title: "Guardar los de baja prioridad en el historial"
                last: true
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.prefs.lowHistory === true
                    onToggled: function (v) { root.set("Notifications", "LowPriorityHistory", v ? "true" : "false") }
                }
            }
        }

        Text { text: "Progreso y contadores"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "download"
                title: "Progreso de copias y descargas en el dock"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.prefs.jobsPanel === true
                    onToggled: function (v) { root.set("Jobs", "InTaskManager", v ? "true" : "false") }
                }
            }
            RowItem {
                width: parent.width
                title: "Progreso como aviso emergente"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.prefs.jobsPopup === true
                    onToggled: function (v) { root.set("Jobs", "InNotifications", v ? "true" : "false") }
                }
            }
            RowItem {
                width: parent.width
                title: "Contadores de no leídos en el dock"
                last: true
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.prefs.badges === true
                    onToggled: function (v) { root.set("Badges", "InTaskManager", v ? "true" : "false") }
                }
            }
        }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "layout-grid"
                title: "Notificaciones por aplicación"
                desc: "Permitir, silenciar o quitar del historial a cada programa"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Abrir ajustes"
                    onClicked: System.openKcm(["kcm_notifications"])
                }
            }
        }
    }

    Toast { id: toast; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 70 }
}
