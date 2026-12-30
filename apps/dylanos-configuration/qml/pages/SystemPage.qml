import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Página de inicio del prototipo: tarjeta de equipo + configuración rápida.
ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    property var info: ({})
    property var net: System.network()
    property var bt: System.bluetooth()
    property var storage: ({})

    function refresh() {
        info = System.sysInfo()
        storage = System.storage()
        System.refreshNetwork()
        System.refreshBluetooth()
    }
    Component.onCompleted: Qt.callLater(refresh)
    Connections {
        target: System
        function onNetworkChanged() { root.net = System.network() }
        function onBluetoothChanged() { root.bt = System.bluetooth() }
    }

    Column {
        id: col
        x: 32
        y: 4
        width: root.width - 64
        spacing: 16

        // ---- Tarjeta de equipo ----
        Rectangle {
            width: parent.width
            height: 212
            radius: 16
            color: Theme.c.surface
            border.width: 1
            border.color: Theme.c.border

            Row {
                anchors.fill: parent
                anchors.margins: 24
                spacing: Theme.compact ? 20 : 32

                Image {
                    anchors.verticalCenter: parent.verticalCenter
                    source: "qrc:/assets/logo.png"
                    fillMode: Image.PreserveAspectFit
                    width: Theme.compact ? 88 : 118
                    height: width
                    mipmap: true
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Text { text: "DylanOS"; font.pixelSize: 22; color: Theme.c.text }
                    Row {
                        spacing: 10
                        Text { text: "Versión " + System.version; font.pixelSize: 16; color: Theme.c.text }
                        BadgePill { anchors.verticalCenter: parent.verticalCenter; text: System.releaseChannel }
                    }
                    Text {
                        width: 220
                        text: "El sistema operativo diseñado por Dylan."
                        font.pixelSize: 14
                        color: Theme.c.textDim
                        wrapMode: Text.WordWrap
                    }
                    ActionButton {
                        text: "Ver detalles"
                        icon: "chevron-right"
                        onClicked: Window.window.go("about")
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Repeater {
                        model: [
                            { icon: "laptop", k: "Dispositivo", v: root.info.device || root.info.hostname || "—" },
                            { icon: "cpu", k: "Procesador", v: root.info.cpu || "—" },
                            { icon: "memory-stick", k: "Memoria RAM", v: root.info.memoryGb || "—" },
                            { icon: "hard-drive", k: "Almacenamiento", v: (root.storage.freeGb || 0) + " GB disponibles" }
                        ]
                        delegate: Row {
                            required property var modelData
                            spacing: 14
                            LucideIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: modelData.icon
                                color: Theme.c.textDim
                                size: 20
                            }
                            Column {
                                Text { text: modelData.k; font.pixelSize: 13; color: Theme.c.textDim }
                                Text {
                                    text: modelData.v
                                    font.pixelSize: 14
                                    color: Theme.c.text
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, col.width - (Theme.compact ? 380 : 480))
                                }
                            }
                        }
                    }
                }
            }

        }

        Text { text: "Configuración rápida"; font.pixelSize: 18; color: Theme.c.text }

        Flow {
            width: parent.width
            spacing: 16

            Repeater {
                model: [
                    { key: "wifi", icon: root.net.wifiEnabled ? "wifi" : "wifi-off", color: "#d4202f", title: "Wi-Fi", toggle: true, route: "network",
                      desc: root.net.wifiEnabled ? (root.net.connectedSsid ? root.net.connectedSsid : (root.net.ethernet ? "Por cable" : "Sin conexión")) : "Desactivado" },
                    { key: "bt", icon: "bluetooth", color: "#2f7be8", title: "Bluetooth", toggle: true, route: "bluetooth",
                      desc: root.bt.adapter === false ? "Sin adaptador" : root.bt.powered ? root.btSummary() : "Desactivado" },
                    { key: "dark", icon: Theme.dark ? "moon" : "sun", color: "#c9c3c4", title: "Modo oscuro", toggle: true, route: "personalization", tab: "Apariencia",
                      desc: Theme.dark ? "Activado" : "Desactivado" },
                    { icon: "sun", color: "#e8702a", title: "Pantalla", desc: "Brillo, escala, luz nocturna", route: "display" },
                    { icon: "volume-2", color: "#d4202f", title: "Sonido", desc: "Volumen, salida, entrada", route: "sound" },
                    { icon: "image", color: "#d4202f", title: "Fondo de pantalla", desc: "Temas del escritorio", route: "personalization", tab: "Fondo de pantalla" },
                    { icon: "refresh-cw", color: "#d4202f", title: "Actualizaciones", desc: "Sistema y actualizaciones", route: "updates" },
                    { icon: "hard-drive", color: "#d4202f", title: "Almacenamiento", desc: (root.storage.freeGb || 0) + " GB disponibles", route: "storage" },
                    { icon: "battery", color: "#4caf50", title: "Energía", desc: "Perfil, suspensión, batería", route: "power" },
                    { icon: "user", color: "#3d8bf0", title: "Cuentas", desc: "Tu información, inicio de sesión", route: "accounts" },
                    { icon: "bell", color: "#d4202f", title: "Notificaciones", desc: "No molestar y avisos", route: "notifications" },
                    { icon: "lock", color: "#d4202f", title: "Privacidad", desc: "Bloqueo, cámara, micrófono", route: "privacy" }
                ]
                delegate: Rectangle {
                    id: tile
                    required property var modelData
                    // 2 columnas en modo compacto, 3 en el resto.
                    width: (col.width - (Theme.compact ? 16 : 32)) / (Theme.compact ? 2 : 3)
                    height: 84
                    radius: Theme.radiusCard
                    color: quickMouse.containsMouse ? Theme.c.surfaceHover : Theme.c.surface
                    border.width: 1
                    border.color: Theme.c.border

                    MouseArea {
                        id: quickMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Window.window.go(tile.modelData.route || "system", tile.modelData.tab || "")
                    }

                    IconTile {
                        id: tileIcon
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        icon: tile.modelData.icon
                        tileColor: tile.modelData.color
                        size: 48
                        plain: true
                    }
                    Column {
                        anchors.left: tileIcon.right
                        anchors.leftMargin: 16
                        anchors.right: tileToggle.visible ? tileToggle.left : chevron.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        Text { width: parent.width; text: tile.modelData.title; font.pixelSize: 16; color: Theme.c.text; elide: Text.ElideRight }
                        Text { width: parent.width; text: tile.modelData.desc; font.pixelSize: 14; color: Theme.c.textDim; elide: Text.ElideRight }
                    }
                    // El interruptor actúa; el resto de la tarjeta navega a su página.
                    DToggle {
                        id: tileToggle
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        visible: tile.modelData.toggle === true
                        enabled: tile.modelData.key !== "bt" || root.bt.adapter !== false
                        on: tile.modelData.key === "wifi" ? (root.net.wifiEnabled || false)
                            : tile.modelData.key === "bt" ? (root.bt.powered || false)
                            : Theme.dark
                        onToggled: function (v) {
                            if (tile.modelData.key === "wifi") {
                                System.setWifi(v)
                                System.refreshNetwork()
                            } else if (tile.modelData.key === "bt") {
                                System.setBluetooth(v)
                                System.refreshBluetooth()
                            } else {
                                root.applyDark(v)
                            }
                        }
                    }
                    LucideIcon {
                        id: chevron
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !tileToggle.visible
                        name: "chevron-right"
                        color: Theme.c.textDim
                        size: 20
                    }
                }
            }
        }
    }

    function btSummary() {
        const devs = (root.bt.devices || []).filter(function (d) { return d.connected })
        if (devs.length === 1)
            return devs[0].name || "1 dispositivo"
        if (devs.length > 1)
            return devs.length + " dispositivos"
        return "Activado"
    }

    // Mismo criterio que Personalización: DylanOS oscuro/claro, luego Breeze
    // y, si no hay ninguno, el primer esquema instalado de ese tipo.
    function applyDark(dark) {
        const schemes = System.colorSchemes()
        const preferred = dark ? ["DylanOSDark", "BreezeDark"] : ["DylanOSLight", "BreezeLight"]
        for (const name of preferred)
            for (const s of schemes)
                if (s.name === name)
                    return System.applyColorScheme(name)
        for (const s of schemes)
            if (s.dark === dark)
                return System.applyColorScheme(s.name)
        return false
    }
}
