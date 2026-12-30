import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Bluetooth y dispositivos: adaptador, emparejados y búsqueda reales
// (bluetoothctl). Todo se carga al abrir la página y cada acción informa
// de su resultado real.
ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    // "state" sin calificar dentro de Items hijos resuelve a la propiedad
    // integrada Item.state (string "") y oculta este objeto: SIEMPRE usar
    // root.state en los bindings.
    property var state: System.bluetooth()
    property bool scanning: false
    property string busyMac: ""
    readonly property var devices: root.state.devices || []
    readonly property var discovered: root.state.discovered || []

    function refresh() { System.refreshBluetooth() }
    Component.onCompleted: refresh()
    Connections {
        target: System
        function onBluetoothChanged() { root.state = System.bluetooth() }
        function onTaskDone(tag, ok, output) {
            const t = tag.toString()
            if (t === "bt:scan") {
                root.scanning = false
                return
            }
            if (!t.startsWith("bt:"))
                return
            root.busyMac = ""
            const what = t.startsWith("bt:pair:") ? "Dispositivo emparejado"
                       : t.startsWith("bt:connect:") ? "Dispositivo conectado"
                       : "Dispositivo desconectado"
            toast.show(ok ? what : ("Error: " + (output || "el dispositivo no respondió")))
            root.refresh()
        }
    }

    function iconFor(dev) {
        const k = (dev.kind || "").toLowerCase()
        const n = (dev.name || "").toLowerCase()
        if (k.startsWith("audio") || n.includes("head") || n.includes("buds") || n.includes("audio"))
            return "headphones"
        if (k === "input-keyboard" || n.includes("keyboard") || n.includes("teclado"))
            return "keyboard"
        if (k === "input-mouse" || k === "input-tablet" || n.includes("mouse"))
            return "mouse"
        if (k === "phone" || n.includes("phone"))
            return "smartphone"
        if (k === "computer")
            return "laptop"
        return "bluetooth"
    }

    Column {
        x: 32
        y: 4
        width: root.width - 64
        spacing: 16

        EmptyState {
            visible: !System.has("bluetoothctl")
            width: parent.width
            icon: "bluetooth"
            title: "Bluetooth no disponible"
            desc: "No se encontró bluetoothctl (BlueZ) en este sistema."
        }

        GroupBox {
            visible: System.has("bluetoothctl")
            width: parent.width
            RowItem {
                width: parent.width
                icon: "bluetooth"
                title: "Bluetooth"
                desc: root.state.adapter === false ? "No se detectó ningún adaptador Bluetooth"
                      : root.state.powered ? "Activado · visible como \"" + (root.state.name || "equipo") + "\"" : "Desactivado"
                last: true
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: root.state.adapter !== false
                    on: root.state.powered === true
                    onToggled: function (v) {
                        System.setBluetooth(v)
                        root.refresh()
                    }
                }
            }
        }

        EmptyState {
            visible: System.has("bluetoothctl") && root.state.adapter !== false && !root.state.powered
            width: parent.width
            icon: "bluetooth"
            title: "Bluetooth desactivado"
            desc: "Actívalo para ver y conectar dispositivos."
        }

        Text {
            visible: root.state.powered === true
            text: "Mis dispositivos"
            font.pixelSize: 18
            color: Theme.c.text
        }

        EmptyState {
            visible: root.state.powered === true && root.devices.length === 0
            width: parent.width
            icon: "bluetooth"
            title: "Sin dispositivos emparejados"
            desc: "Pon el dispositivo en modo de vinculación y pulsa «Buscar dispositivos»."
        }

        GroupBox {
            visible: root.state.powered === true && root.devices.length > 0
            width: parent.width
            Repeater {
                model: root.devices
                delegate: RowItem {
                    required property var modelData
                    required property int index
                    width: parent.width
                    icon: root.iconFor(modelData)
                    iconColor: modelData.connected ? "#2f7be8" : Theme.accent
                    title: modelData.name || modelData.mac
                    desc: (modelData.connected ? "Conectado" : "Emparejado")
                          + (modelData.battery !== undefined ? " · Batería " + modelData.battery + "%" : "")
                    last: index === root.devices.length - 1
                    ActionButton {
                        anchors.verticalCenter: parent.verticalCenter
                        enabled2: root.busyMac === ""
                        text: root.busyMac === modelData.mac ? "…" : (modelData.connected ? "Desconectar" : "Conectar")
                        variant: modelData.connected ? "ghost" : "primary"
                        onClicked: {
                            root.busyMac = modelData.mac
                            if (modelData.connected)
                                System.btDisconnect(modelData.mac)
                            else
                                System.btConnect(modelData.mac)
                        }
                    }
                    ActionButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Olvidar"
                        variant: "danger"
                        onClicked: forgetDialog.openFor(modelData)
                    }
                }
            }
        }

        Item {
            visible: root.state.powered === true
            width: parent.width
            height: 32
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Añadir dispositivo"
                font.pixelSize: 18
                color: Theme.c.text
            }
            ActionButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                enabled2: !root.scanning
                text: root.scanning ? "Buscando…" : "Buscar dispositivos"
                icon: "search"
                variant: "primary"
                onClicked: {
                    root.scanning = true
                    System.btScan()
                }
            }
        }

        Text {
            visible: root.state.powered === true && root.discovered.length === 0
            width: parent.width
            text: root.scanning ? "Buscando dispositivos cercanos durante unos segundos…"
                                : "Pon el dispositivo en modo de vinculación (suele bastar con mantener pulsado su botón de encendido o de Bluetooth) y busca."
            font.pixelSize: 13
            color: Theme.c.textDim
            wrapMode: Text.WordWrap
        }

        GroupBox {
            visible: root.state.powered === true && root.discovered.length > 0
            width: parent.width
            Repeater {
                model: root.discovered
                delegate: RowItem {
                    required property var modelData
                    required property int index
                    width: parent.width
                    icon: root.iconFor(modelData)
                    title: modelData.name || modelData.mac
                    desc: modelData.mac
                    last: index === root.discovered.length - 1
                    ActionButton {
                        anchors.verticalCenter: parent.verticalCenter
                        enabled2: root.busyMac === ""
                        text: root.busyMac === modelData.mac ? "Emparejando…" : "Emparejar"
                        variant: "primary"
                        onClicked: {
                            root.busyMac = modelData.mac
                            System.btPair(modelData.mac)
                        }
                    }
                }
            }
        }

        GroupBox {
            visible: root.state.powered === true
            width: parent.width
            RowItem {
                width: parent.width
                title: "Opciones avanzadas"
                desc: "Transferencia de archivos, visibilidad y nombre del equipo"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Abrir Bluetooth"
                    onClicked: System.openKcm(["kcm_bluetooth"])
                }
            }
        }
    }

    Dlg {
        id: forgetDialog
        property var device: ({})
        function openFor(dev) {
            device = dev
            open()
        }
        title: "¿Olvidar " + (device.name || device.mac || "el dispositivo") + "?"
        Text {
            width: parent.width
            text: "Tendrás que volver a emparejarlo para usarlo con este equipo."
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
                    if (System.btRemove(forgetDialog.device.mac))
                        toast.show("Dispositivo olvidado")
                    else
                        toast.show("No se pudo olvidar: " + System.lastError())
                    root.refresh()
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
