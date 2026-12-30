import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Red e Internet: Wi-Fi real vía NetworkManager (nmcli). El estado se pide
// al abrir la página y se refresca con networkChanged; las acciones lentas
// (conectar, buscar, olvidar) son asíncronas y avisan de su resultado real.
ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    property var state: System.network()
    property bool scanning: false
    property string connecting: ""
    readonly property var details: root.state.details || ({})
    readonly property var networks: root.state.networks || []

    function refresh() { System.refreshNetwork() }
    Component.onCompleted: refresh()
    Timer {
        // Las redes visibles cambian solas: se recargan mientras la página está abierta.
        interval: 15000
        running: root.state.wifiEnabled === true
        repeat: true
        onTriggered: root.refresh()
    }
    Connections {
        target: System
        function onNetworkChanged() { root.state = System.network() }
        function onTaskDone(tag, ok, output) {
            const t = tag.toString()
            if (t.startsWith("wifi:")) {
                root.connecting = ""
                toast.show(ok ? "Conectado a " + t.substring(5) : ("No se pudo conectar: " + output))
                root.refresh()
            } else if (t === "net:rescan") {
                root.scanning = false
                root.refresh()
            } else if (t.startsWith("net:forget:")) {
                toast.show(ok ? "Red olvidada" : ("No se pudo olvidar: " + output))
                root.refresh()
            }
        }
    }

    Column {
        x: 32
        y: 4
        width: root.width - 64
        spacing: 16

        EmptyState {
            visible: root.state.available === false && root.state.networks !== undefined && !System.has("nmcli")
            width: parent.width
            icon: "wifi-off"
            title: "NetworkManager no está disponible"
            desc: "No se encontró nmcli en este sistema."
        }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: root.state.wifiEnabled ? "wifi" : "wifi-off"
                title: "Wi-Fi"
                desc: root.state.wifiEnabled ? (root.state.connectedSsid ? "Conectado a " + root.state.connectedSsid : "Sin conexión") : "Desactivado"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.state.wifiEnabled === true
                    onToggled: function (v) {
                        System.setWifi(v)
                        root.refresh()
                    }
                }
            }
            RowItem {
                width: parent.width
                icon: "network"
                title: "Ethernet"
                desc: root.state.ethernet ? "Conectado por cable" : "Cable desconectado"
                last: true
                BadgePill {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.state.ethernet ? "Conectado" : "Sin cable"
                    tone: root.state.ethernet ? "#3ecf6e" : Theme.c.textDim
                }
            }
        }

        // ---- Conexión activa: datos reales de nmcli device show ----
        Text {
            visible: root.details.device !== undefined
            text: "Conexión actual"
            font.pixelSize: 18
            color: Theme.c.text
        }
        GroupBox {
            visible: root.details.device !== undefined
            width: parent.width
            Repeater {
                model: [
                    { k: "Red", v: (root.details.connection || "—") + " · " + (root.details.type === "wifi" ? "Wi-Fi" : "Ethernet") + " (" + (root.details.device || "") + ")" },
                    { k: "Dirección IPv4", v: root.details.ip || "—" },
                    { k: "Puerta de enlace", v: root.details.gateway || "—" },
                    { k: "DNS", v: root.details.dns || "—" },
                    { k: "Dirección IPv6", v: root.details.ip6 || "—" },
                    { k: "Dirección física (MAC)", v: root.details.mac || "—" }
                ]
                delegate: RowItem {
                    required property var modelData
                    required property int index
                    width: parent.width
                    title: modelData.k
                    last: index === 5
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.v
                        font.pixelSize: 14
                        color: Theme.c.textDim
                        elide: Text.ElideMiddle
                        width: Math.min(implicitWidth, 360)
                    }
                }
            }
        }

        Item {
            width: parent.width
            height: 32
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Redes disponibles"
                font.pixelSize: 18
                color: Theme.c.text
            }
            ActionButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: root.state.wifiEnabled === true
                enabled2: !root.scanning
                text: root.scanning ? "Buscando…" : "Buscar redes"
                icon: "refresh-cw"
                onClicked: {
                    root.scanning = true
                    System.wifiRescan()
                }
            }
        }

        EmptyState {
            visible: !root.state.wifiEnabled
            width: parent.width
            icon: "wifi-off"
            title: "Wi-Fi desactivado"
            desc: "Actívalo para ver las redes disponibles."
        }

        EmptyState {
            visible: root.state.wifiEnabled === true && root.networks.length === 0
            width: parent.width
            icon: "wifi"
            title: "No se encontraron redes"
            desc: "Comprueba que el adaptador inalámbrico está activo o pulsa «Buscar redes»."
        }

        GroupBox {
            visible: root.state.wifiEnabled === true && root.networks.length > 0
            width: parent.width
            Repeater {
                model: root.networks
                delegate: RowItem {
                    required property var modelData
                    required property int index
                    width: parent.width
                    icon: "wifi"
                    iconColor: modelData.active ? "#3ecf6e" : Theme.accent
                    title: modelData.ssid || "(red oculta)"
                    desc: (modelData.active ? "Conectado · " : "") + "Señal " + modelData.signal + "%" + (modelData.secure ? " · Protegida" : " · Abierta")
                    last: index === root.networks.length - 1
                    LucideIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: modelData.secure
                        name: "lock"
                        color: Theme.c.textDim
                        size: 15
                    }
                    ActionButton {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: modelData.active
                        text: "Olvidar"
                        variant: "danger"
                        onClicked: forgetDialog.openFor(modelData.ssid)
                    }
                    ActionButton {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !modelData.active && modelData.ssid !== ""
                        enabled2: root.connecting === ""
                        text: root.connecting === modelData.ssid ? "Conectando…" : "Conectar"
                        variant: "primary"
                        onClicked: {
                            if (modelData.secure) {
                                passwordDialog.openFor(modelData.ssid)
                            } else {
                                root.connecting = modelData.ssid
                                System.connectWifi(modelData.ssid, "")
                            }
                        }
                    }
                }
            }
        }

        Text { text: "Configuración avanzada"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "shield"
                title: "VPN, proxy, DNS y redes ocultas"
                desc: "Perfiles de conexión completos de NetworkManager"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Abrir conexiones"
                    onClicked: System.openKcm(["kcm_networkmanagement"])
                }
            }
        }
    }

    Dlg {
        id: passwordDialog
        property string ssid: ""
        function openFor(target) {
            ssid = target
            passwordInput.text = ""
            showPassword.checked = false
            open()
            passwordInput.forceActiveFocus()
        }
        function submit() {
            if (passwordInput.text.length < 8)
                return
            root.connecting = passwordDialog.ssid
            System.connectWifi(passwordDialog.ssid, passwordInput.text)
            passwordDialog.close()
        }
        title: "Conectar a " + ssid
        width: 440
        Text {
            width: parent.width
            text: "Introduce la contraseña de la red protegida."
            font.pixelSize: 14
            color: Theme.c.textDim
            wrapMode: Text.WordWrap
        }
        Rectangle {
            width: parent.width
            height: 40
            radius: Theme.radiusControl
            color: Theme.c.field
            border.width: 1
            border.color: passwordInput.activeFocus ? Theme.accent : Theme.c.border
            TextInput {
                id: passwordInput
                anchors.fill: parent
                anchors.margins: 10
                echoMode: showPassword.checked ? TextInput.Normal : TextInput.Password
                color: Theme.c.text
                font.pixelSize: 14
                focus: true
                clip: true
                Keys.onReturnPressed: passwordDialog.submit()
                Keys.onEnterPressed: passwordDialog.submit()
            }
        }
        Row {
            spacing: 10
            DToggle {
                id: showPassword
                property bool checked: false
                on: checked
                onToggled: function (v) { checked = v }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Mostrar contraseña"
                font.pixelSize: 13
                color: Theme.c.textDim
            }
        }
        Text {
            visible: passwordInput.text.length > 0 && passwordInput.text.length < 8
            text: "Las contraseñas WPA tienen al menos 8 caracteres."
            font.pixelSize: 12
            color: Theme.accentStrong
        }
        actions: [
            ActionButton {
                text: "Cancelar"
                onClicked: passwordDialog.close()
            },
            ActionButton {
                text: "Conectar"
                variant: "primary"
                enabled2: passwordInput.text.length >= 8
                onClicked: passwordDialog.submit()
            }
        ]
    }

    Dlg {
        id: forgetDialog
        property string ssid: ""
        function openFor(target) {
            ssid = target
            open()
        }
        title: "¿Olvidar " + ssid + "?"
        Text {
            width: parent.width
            text: "Se borrará la contraseña guardada y el equipo se desconectará de esta red."
            font.pixelSize: 14
            color: Theme.c.textDim
            wrapMode: Text.WordWrap
        }
        actions: [
            ActionButton {
                text: "Cancelar"
                onClicked: forgetDialog.close()
            },
            ActionButton {
                text: "Olvidar"
                variant: "primary"
                onClicked: {
                    forgetDialog.close()
                    System.forgetWifi(forgetDialog.ssid)
                }
            }
        ]
    }

    Toast {
        id: toast
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 70
    }
}
