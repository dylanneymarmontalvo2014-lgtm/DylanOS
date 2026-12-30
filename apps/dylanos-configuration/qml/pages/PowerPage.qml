import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Energía y batería: perfil real (power-profiles-daemon), batería y su
// salud (/sys) y las acciones de inactividad, tapa y botón de encendido de
// powerdevil (powerdevilrc, recargado por DBus al momento).
ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    property var state: ({})
    // Perfil de powerdevil que se está editando: AC (corriente) o Battery.
    property string profile: "AC"
    property var pd: ({})
    readonly property var battery: root.state.battery || ({})
    readonly property bool hasBattery: root.battery.present === true

    readonly property var screenOptions: [
        { label: "Nunca", value: 0 }, { label: "1 minuto", value: 60 }, { label: "2 minutos", value: 120 },
        { label: "5 minutos", value: 300 }, { label: "10 minutos", value: 600 }, { label: "15 minutos", value: 900 },
        { label: "30 minutos", value: 1800 }
    ]
    readonly property var suspendOptions: [
        { label: "Nunca", value: 0 }, { label: "5 minutos", value: 300 }, { label: "10 minutos", value: 600 },
        { label: "15 minutos", value: 900 }, { label: "30 minutos", value: 1800 }, { label: "1 hora", value: 3600 }
    ]
    // Valores de PowerDevil::PowerButtonAction.
    readonly property var lidOptions: [
        { label: "Suspender", value: "1" }, { label: "Apagar la pantalla", value: "64" },
        { label: "Bloquear la pantalla", value: "32" }, { label: "No hacer nada", value: "0" }
    ]
    readonly property var buttonOptions: [
        { label: "Preguntar qué hacer", value: "16" }, { label: "Apagar", value: "8" },
        { label: "Suspender", value: "1" }, { label: "Bloquear la pantalla", value: "32" },
        { label: "No hacer nada", value: "0" }
    ]

    function refresh() {
        state = System.power()
        readPowerdevil()
    }
    function key(group, k) { return System.configString("powerdevilrc", root.profile + "][" + group, k) }
    function readPowerdevil() {
        const offEnabled = key("Display", "TurnOffDisplayWhenIdle")
        const offSec = parseInt(key("Display", "TurnOffDisplayIdleTimeoutSec"), 10)
        const suspendAction = key("SuspendAndShutdown", "AutoSuspendAction")
        const suspendSec = parseInt(key("SuspendAndShutdown", "AutoSuspendIdleTimeoutSec"), 10)
        pd = {
            screen: offEnabled === "false" ? "Nunca" : isNaN(offSec) ? "" : secondsLabel(screenOptions, offSec),
            suspend: suspendAction === "0" ? "Nunca" : isNaN(suspendSec) ? "" : secondsLabel(suspendOptions, suspendSec),
            lid: labelFor(lidOptions, key("SuspendAndShutdown", "LidAction") || "1"),
            button: labelFor(buttonOptions, key("SuspendAndShutdown", "PowerButtonAction") || "16")
        }
    }
    function secondsLabel(list, sec) {
        for (const o of list)
            if (o.value === sec)
                return o.label
        return sec >= 60 ? Math.round(sec / 60) + " minutos" : sec + " segundos"
    }
    function labelFor(list, value) {
        for (const o of list)
            if (o.value === value)
                return o.label
        return list[0].label
    }
    function valueFor(list, label) {
        for (const o of list)
            if (o.label === label)
                return o.value
        return list[0].value
    }
    function write(group, k, value, allProfiles) {
        const profiles = allProfiles ? ["AC", "Battery", "LowBattery"] : [root.profile]
        for (const p of profiles)
            System.writeConfig("powerdevilrc", p + "][" + group, k, value)
    }
    function done() {
        System.reloadPowerManagement()
        readPowerdevil()
    }

    Component.onCompleted: Qt.callLater(refresh)
    onProfileChanged: readPowerdevil()
    Timer {
        // La carga de la batería cambia sola mientras la página está abierta.
        interval: 30000
        running: root.hasBattery
        repeat: true
        onTriggered: root.state = System.power()
    }

    Column {
        x: 32
        y: 4
        width: root.width - 64
        spacing: 16

        Rectangle {
            width: parent.width
            height: 110
            radius: Theme.radiusCard
            color: Theme.c.surface
            border.width: 1
            border.color: Theme.c.border

            Row {
                anchors.fill: parent
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 16
                LucideIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.hasBattery ? (root.battery.charging ? "battery-charging" : "battery") : "power"
                    color: "#4caf50"
                    size: 44
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 80
                    spacing: 8
                    Text {
                        text: root.hasBattery ? root.battery.percent + "%" : "Conectado a la corriente"
                        font.pixelSize: 22
                        color: Theme.c.text
                    }
                    Text {
                        text: root.hasBattery
                              ? (root.battery.full ? "Carga completa" : root.battery.charging ? "Cargando"
                                 : root.battery.status === "Not charging" ? "Conectado, sin cargar" : "Usando la batería")
                                + (root.battery.health !== undefined ? " · Salud de la batería " + root.battery.health + "%" : "")
                                + (root.battery.cycles !== undefined ? " · " + root.battery.cycles + " ciclos" : "")
                              : "Este equipo no tiene batería"
                        font.pixelSize: 13
                        color: Theme.c.textDim
                    }
                    Meter {
                        visible: root.hasBattery
                        width: parent.width
                        pct: root.hasBattery && root.state.battery.percent !== undefined
                             ? Number(root.state.battery.percent) : 0
                        barColor: "#4caf50"
                    }
                }
            }
        }

        Text { visible: root.state.available !== false; text: "Modo de energía"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            visible: root.state.available !== false
            RowItem {
                width: parent.width
                icon: "zap"
                title: "Perfil"
                desc: root.state.profile === "power-saver" ? "Menos consumo y calor; algo menos de rendimiento"
                      : root.state.profile === "performance" ? "Máximo rendimiento; más consumo"
                      : "Equilibrio entre rendimiento y consumo"
                last: true
                DSegmented {
                    anchors.verticalCenter: parent.verticalCenter
                    value: root.state.profile === "power-saver" ? "Ahorro"
                           : root.state.profile === "performance" ? "Rendimiento" : "Equilibrado"
                    options: ["Ahorro", "Equilibrado", "Rendimiento"]
                    onPicked: function (v) {
                        const map = { "Ahorro": "power-saver", "Equilibrado": "balanced", "Rendimiento": "performance" }
                        System.setPowerProfile(map[v])
                        root.state = System.power()
                    }
                }
            }
        }

        GroupBox {
            width: parent.width
            visible: root.state.available === false
            RowItem {
                width: parent.width
                icon: "zap"
                title: "Perfiles de energía"
                desc: "power-profiles-daemon no está disponible en este sistema"
                last: true
            }
        }

        Item {
            width: parent.width
            height: 38
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Inactividad"; font.pixelSize: 18; color: Theme.c.text }
            DSegmented {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: root.hasBattery
                value: root.profile === "AC" ? "Con corriente" : "Con batería"
                options: ["Con corriente", "Con batería"]
                onPicked: function (v) { root.profile = v === "Con corriente" ? "AC" : "Battery" }
            }
        }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "monitor"
                title: "Apagar la pantalla tras"
                DSelect {
                    anchors.verticalCenter: parent.verticalCenter
                    menuWidth: 170
                    placeholder: "Predeterminado"
                    value: root.pd.screen || ""
                    options: root.screenOptions.map(function (o) { return o.label })
                    onPicked: function (v) {
                        const sec = root.valueFor(root.screenOptions, v)
                        root.write("Display", "TurnOffDisplayWhenIdle", sec > 0 ? "true" : "false")
                        if (sec > 0)
                            root.write("Display", "TurnOffDisplayIdleTimeoutSec", String(sec))
                        root.done()
                    }
                }
            }
            RowItem {
                width: parent.width
                icon: "moon"
                title: "Suspender tras"
                desc: "Guarda la sesión en memoria y apaga casi todo el equipo"
                last: true
                DSelect {
                    anchors.verticalCenter: parent.verticalCenter
                    menuWidth: 170
                    placeholder: "Predeterminado"
                    value: root.pd.suspend || ""
                    options: root.suspendOptions.map(function (o) { return o.label })
                    onPicked: function (v) {
                        const sec = root.valueFor(root.suspendOptions, v)
                        root.write("SuspendAndShutdown", "AutoSuspendAction", sec > 0 ? "1" : "0")
                        if (sec > 0)
                            root.write("SuspendAndShutdown", "AutoSuspendIdleTimeoutSec", String(sec))
                        root.done()
                    }
                }
            }
        }

        Text { text: "Botones y tapa"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                visible: root.state.lid === true
                icon: "laptop"
                title: "Al cerrar la tapa"
                DSelect {
                    anchors.verticalCenter: parent.verticalCenter
                    menuWidth: 210
                    value: root.pd.lid || ""
                    options: root.lidOptions.map(function (o) { return o.label })
                    onPicked: function (v) {
                        root.write("SuspendAndShutdown", "LidAction", root.valueFor(root.lidOptions, v), true)
                        root.done()
                    }
                }
            }
            RowItem {
                width: parent.width
                icon: "power"
                title: "Al pulsar el botón de encendido"
                DSelect {
                    anchors.verticalCenter: parent.verticalCenter
                    menuWidth: 210
                    value: root.pd.button || ""
                    options: root.buttonOptions.map(function (o) { return o.label })
                    onPicked: function (v) {
                        root.write("SuspendAndShutdown", "PowerButtonAction", root.valueFor(root.buttonOptions, v), true)
                        root.done()
                    }
                }
            }
            RowItem {
                width: parent.width
                title: "Atenuado, brillo por perfil y batería crítica"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Más opciones"
                    onClicked: System.openKcm(["kcm_powerdevilprofilesconfig", "kcm_powerdevilglobalconfig"])
                }
            }
        }
    }
}
