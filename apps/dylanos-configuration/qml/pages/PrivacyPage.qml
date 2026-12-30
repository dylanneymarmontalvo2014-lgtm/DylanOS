import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Privacidad y seguridad: bloqueo de pantalla (kscreenlockerrc), cámara y
// micrófono en uso (procesos y flujos reales), historial de actividad
// (kactivitymanagerd) y KDE User Feedback. Sin estados inventados.
ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    property var audio: System.audio()
    property var camera: ({ devices: [], users: [] })
    property var micUsers: []
    property bool autolock: true
    property bool lockOnResume: true
    property int timeout: 5
    property int grace: 5
    property bool remember: true
    property int feedbackLevel: 0

    function readLocker() {
        const auto = System.configString("kscreenlockerrc", "Daemon", "Autolock")
        const resume = System.configString("kscreenlockerrc", "Daemon", "LockOnResume")
        const t = parseInt(System.configString("kscreenlockerrc", "Daemon", "Timeout"), 10)
        const g = parseInt(System.configString("kscreenlockerrc", "Daemon", "LockGrace"), 10)
        // Valores por defecto de KScreenLocker cuando la clave no existe.
        autolock = auto !== "false"
        lockOnResume = resume !== "false"
        timeout = isNaN(t) ? 5 : t
        grace = isNaN(g) ? 5 : g
        remember = System.configString("kactivitymanagerd-pluginsrc",
                                       "Plugin-org.kde.ActivityManager.Resources.Scoring",
                                       "what-to-remember") !== "2"
        const level = parseInt(System.configString("PlasmaUserFeedback", "Global", "FeedbackLevel"), 10)
        feedbackLevel = isNaN(level) ? 0 : level
    }
    function refreshDevices() {
        camera = System.cameraInfo()
        System.refreshAudio()
        System.execAsync("privacy:mic", "pactl", ["list", "source-outputs"])
    }
    function writeLocker(key, value) {
        System.writeConfig("kscreenlockerrc", "Daemon", key, value)
        System.reloadScreenLocker()
        readLocker()
    }
    function minutesLabel(m) { return m + (m === 1 ? " minuto" : " minutos") }
    function graceLabel(s) {
        return s === 0 ? "Al instante" : s < 60 ? s + " segundos" : (s / 60) + " minuto" + (s === 60 ? "" : "s")
    }

    Component.onCompleted: {
        readLocker()
        refreshDevices()
    }
    Timer {
        // Cámara y micrófono pueden empezar a usarse en cualquier momento.
        interval: 5000
        running: true
        repeat: true
        onTriggered: root.refreshDevices()
    }
    Connections {
        target: System
        function onAudioChanged() { root.audio = System.audio() }
        function onTaskDone(tag, ok, output) {
            if (tag !== "privacy:mic")
                return
            const users = []
            const blocks = ok ? output.split(/Source Output #/) : []
            for (const b of blocks) {
                const app = /application\.name = "([^"]*)"/.exec(b)
                const media = /media\.name = "([^"]*)"/.exec(b)
                // Los medidores de nivel de Plasma no son una grabación.
                if (!app || (media && /peak detect/i.test(media[1])))
                    continue
                if (users.indexOf(app[1]) < 0)
                    users.push(app[1])
            }
            root.micUsers = users
        }
    }

    Column {
        x: 32
        y: 4
        width: root.width - 64
        spacing: 16

        Item {
            width: parent.width
            height: 32
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Bloqueo de pantalla"; font.pixelSize: 18; color: Theme.c.text }
            ActionButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "Bloquear ahora"
                icon: "lock"
                onClicked: System.lockScreen()
            }
        }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "lock"
                title: "Bloquear automáticamente"
                desc: root.autolock ? "Tras " + root.minutesLabel(root.timeout) + " sin actividad" : "La sesión no se bloquea sola"
                DSelect {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.autolock
                    menuWidth: 160
                    value: root.minutesLabel(root.timeout)
                    options: [1, 2, 5, 10, 15, 30].map(root.minutesLabel)
                    onPicked: function (v) { root.writeLocker("Timeout", String(parseInt(v, 10))) }
                }
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.autolock
                    onToggled: function (v) { root.writeLocker("Autolock", v ? "true" : "false") }
                }
            }
            RowItem {
                width: parent.width
                title: "Pedir contraseña tras bloquear"
                desc: "Margen para volver sin contraseña cuando se bloquea por inactividad"
                DSelect {
                    anchors.verticalCenter: parent.verticalCenter
                    menuWidth: 160
                    value: root.graceLabel(root.grace)
                    options: [0, 5, 30, 60].map(root.graceLabel)
                    onPicked: function (v) {
                        const map = { "Al instante": 0, "5 segundos": 5, "30 segundos": 30, "1 minuto": 60 }
                        root.writeLocker("LockGrace", String(map[v]))
                    }
                }
            }
            RowItem {
                width: parent.width
                title: "Bloquear al reanudar"
                desc: "Pide la contraseña al volver de la suspensión"
                last: true
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.lockOnResume
                    onToggled: function (v) { root.writeLocker("LockOnResume", v ? "true" : "false") }
                }
            }
        }

        Text { text: "Cámara y micrófono"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "camera"
                iconColor: root.camera.users.length > 0 ? "#3ecf6e" : Theme.accent
                title: "Cámara"
                desc: root.camera.devices.length === 0 ? "No se detectó ninguna cámara"
                      : root.camera.users.length > 0 ? "En uso por " + root.camera.users.join(", ")
                      : "Ninguna aplicación la está usando"
                BadgePill {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.camera.devices.length > 0
                    text: root.camera.users.length > 0 ? "En uso" : "Inactiva"
                    tone: root.camera.users.length > 0 ? "#3ecf6e" : Theme.c.textDim
                }
            }
            RowItem {
                width: parent.width
                icon: "mic"
                iconColor: root.micUsers.length > 0 && root.audio.micMuted !== true ? "#3ecf6e" : Theme.accent
                title: "Permitir el micrófono"
                desc: root.audio.micMuted === true ? "Silenciado: ninguna aplicación recibe audio"
                      : root.micUsers.length > 0 ? "En uso por " + root.micUsers.join(", ")
                      : "Ninguna aplicación está grabando"
                last: true
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: root.audio.available !== false
                    on: root.audio.micMuted !== true
                    onToggled: function (v) {
                        System.setMicMute(!v)
                        System.refreshAudio()
                    }
                }
            }
        }

        Text { text: "Historial de actividad"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "clock"
                title: "Recordar archivos y aplicaciones recientes"
                desc: "Lo usan el menú, Spotlight y los diálogos de archivos"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.remember
                    onToggled: function (v) {
                        System.writeConfig("kactivitymanagerd-pluginsrc",
                                           "Plugin-org.kde.ActivityManager.Resources.Scoring",
                                           "what-to-remember", v ? "0" : "2")
                        System.writeConfig("kdeglobals", "RecentDocuments", "UseRecent", v ? "true" : "false")
                        root.readLocker()
                    }
                }
            }
            RowItem {
                width: parent.width
                icon: "trash-2"
                title: "Borrar historial"
                desc: "Elimina la lista de documentos y aplicaciones usados recientemente"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Borrar"
                    variant: "danger"
                    onClicked: clearDialog.open()
                }
            }
        }

        Text { text: "Datos de uso"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "eye"
                title: "Enviar estadísticas anónimas a KDE"
                desc: "DylanOS no envía datos propios. Esto solo controla KDE User Feedback"
                last: true
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.feedbackLevel > 0
                    onToggled: function (v) {
                        // 16 = información básica del sistema (nivel mínimo de KUserFeedback).
                        System.writeConfig("PlasmaUserFeedback", "Global", "FeedbackLevel", v ? "16" : "0")
                        root.readLocker()
                    }
                }
            }
        }
    }

    Dlg {
        id: clearDialog
        title: "¿Borrar el historial de actividad?"
        Text {
            width: parent.width
            text: "Se vaciarán los documentos recientes y las estadísticas de uso de aplicaciones. Los archivos no se borran."
            font.pixelSize: 14
            color: Theme.c.textDim
            wrapMode: Text.WordWrap
        }
        actions: [
            ActionButton {
                text: "Cancelar"
                onClicked: clearDialog.close()
            },
            ActionButton {
                text: "Borrar historial"
                variant: "primary"
                onClicked: {
                    clearDialog.close()
                    if (System.clearRecentHistory())
                        toast.show("Historial borrado")
                }
            }
        ]
    }

    Toast { id: toast; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 70 }
}
