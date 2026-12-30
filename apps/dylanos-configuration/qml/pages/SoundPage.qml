import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Sonido: volumen, silencio y dispositivos reales vía PulseAudio (pactl).
// El estado se pide al abrir la página (refreshAudio, asíncrono) y se
// actualiza con audioChanged; ningún valor sale de una maqueta.
ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    // "state" sin calificar dentro de un hijo es Item.state (texto vacío):
    // en esta página se usa SIEMPRE root.state.
    property var state: System.audio()
    readonly property bool loading: root.state.sinks === undefined && root.state.available !== false

    function refresh() { System.refreshAudio() }
    Component.onCompleted: refresh()
    Connections {
        target: System
        function onAudioChanged() { root.state = System.audio() }
    }

    function sinkNames() {
        const list = []
        const devices = root.state.sinks || []
        for (let i = 0; i < devices.length; i++)
            list.push(devices[i].description || devices[i].name)
        return list
    }
    function sourceNames() {
        const list = []
        const devices = root.state.sources || []
        for (let i = 0; i < devices.length; i++)
            if (!(devices[i].name || "").endsWith(".monitor"))
                list.push(devices[i].description || devices[i].name)
        return list
    }
    function sinkDescription(name) {
        const devices = root.state.sinks || []
        for (let i = 0; i < devices.length; i++)
            if (devices[i].name === name)
                return devices[i].description || devices[i].name
        return name || ""
    }
    function sourceDescription(name) {
        const devices = root.state.sources || []
        for (let i = 0; i < devices.length; i++)
            if (devices[i].name === name)
                return devices[i].description || devices[i].name
        return name || ""
    }

    function findSink(desc) {
        const devices = root.state.sinks || []
        for (let i = 0; i < devices.length; i++)
            if ((devices[i].description || devices[i].name) === desc)
                return devices[i].name
        return ""
    }
    function findSource(desc) {
        const devices = root.state.sources || []
        for (let i = 0; i < devices.length; i++)
            if ((devices[i].description || devices[i].name) === desc)
                return devices[i].name
        return ""
    }

    Column {
        x: 32
        y: 4
        width: root.width - 64
        spacing: 16

        EmptyState {
            visible: root.state.available === false
            width: parent.width
            icon: "volume-2"
            title: "Sin servidor de sonido"
            desc: "PulseAudio/PipeWire no está disponible en este sistema."
        }

        Text { visible: root.state.available !== false; text: "Salida"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            visible: root.state.available !== false
            width: parent.width
            RowItem {
                width: parent.width
                icon: "speaker"
                title: "Dispositivo de salida"
                desc: root.loading ? "Buscando dispositivos…" : ""
                DSelect {
                    anchors.verticalCenter: parent.verticalCenter
                    menuWidth: 280
                    value: root.sinkDescription(root.state.defaultSink)
                    options: root.sinkNames()
                    onPicked: function (v) {
                        if (System.setDefaultSink(root.findSink(v)))
                            toast.show("Salida: " + v)
                        root.refresh()
                    }
                }
            }
            RowItem {
                width: parent.width
                icon: root.state.muted ? "volume-x" : "volume-2"
                title: "Volumen general"
                desc: root.state.muted ? "Silenciado" : ""
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36
                    height: 36
                    radius: Theme.radiusControl
                    color: root.state.muted ? Theme.accent : Theme.c.surfaceStrong
                    LucideIcon {
                        anchors.centerIn: parent
                        name: root.state.muted ? "volume-x" : "volume-2"
                        color: root.state.muted ? "#ffffff" : Theme.c.text
                        size: 17
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            System.setSinkMute(!root.state.muted)
                            root.refresh()
                        }
                    }
                }
                DSlider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 300
                    showValue: true
                    maximum: 150
                    format: function (v) { return Math.round(v) + "%" }
                    value: root.state.muted ? 0 : (root.state.volume || 0)
                    onMoved: function (v) {
                        System.setSinkVolume(v)
                        if (root.state.muted && v > 0)
                            System.setSinkMute(false)
                    }
                    onReleased: root.refresh()
                }
            }
            RowItem {
                width: parent.width
                icon: "play"
                title: "Probar altavoces"
                desc: "Reproduce el tono de prueba por la salida actual"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Reproducir"
                    icon: "play"
                    onClicked: System.playTestSound()
                }
            }
        }

        Text { visible: root.state.available !== false; text: "Entrada"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            visible: root.state.available !== false
            width: parent.width
            RowItem {
                width: parent.width
                icon: "mic"
                title: "Dispositivo de entrada"
                desc: root.sourceNames().length === 0 && !root.loading ? "No hay micrófonos conectados" : ""
                DSelect {
                    anchors.verticalCenter: parent.verticalCenter
                    menuWidth: 280
                    value: root.sourceDescription(root.state.defaultSource)
                    options: root.sourceNames()
                    onPicked: function (v) {
                        if (System.setDefaultSource(root.findSource(v)))
                            toast.show("Entrada: " + v)
                        root.refresh()
                    }
                }
            }
            RowItem {
                width: parent.width
                title: "Volumen del micrófono"
                DSlider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 300
                    showValue: true
                    enabled: root.state.micMuted !== true
                    value: root.state.micVolume || 0
                    onMoved: function (v) { System.setMicVolume(v) }
                    onReleased: root.refresh()
                }
            }
            RowItem {
                width: parent.width
                title: "Silenciar micrófono"
                desc: "Ninguna aplicación recibirá audio mientras esté activo"
                last: true
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.state.micMuted === true
                    onToggled: function (v) {
                        System.setMicMute(v)
                        root.refresh()
                    }
                }
            }
        }

        Text { visible: root.state.available !== false; text: "Más opciones"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            visible: root.state.available !== false
            width: parent.width
            RowItem {
                width: parent.width
                icon: "bell"
                title: "Sonidos de notificaciones"
                desc: "Silencia los avisos sonoros de todas las aplicaciones"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: !System.configBool("plasmanotifyrc", "DoNotDisturb", "NotificationSoundsMuted")
                    onToggled: function (v) {
                        System.writeConfig("plasmanotifyrc", "DoNotDisturb", "NotificationSoundsMuted", v ? "false" : "true")
                    }
                }
            }
            RowItem {
                width: parent.width
                title: "Perfiles y volumen por aplicación"
                desc: "Perfiles de la tarjeta, balance y volumen de cada programa"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Abrir mezclador"
                    onClicked: System.openKcm(["kcm_pulseaudio"])
                }
            }
        }
    }

    Toast { id: toast; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 70 }
}
