import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Sistema y actualizaciones: estado real de APT (paquetes actualizables según
// las listas descargadas y fecha de la última comprobación), DylanOS Store
// para instalar, unattended-upgrades vía polkit y copias de seguridad con Kup.
ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    property var autoUpd: ({})
    property int pending: -1
    property var pendingNames: []
    property double lastCheck: 0
    property double lastInstall: 0
    property bool savingAuto: false
    property bool wantedAuto: false
    readonly property bool kup: System.has("kup-daemon")

    function refresh() {
        autoUpd = System.autoUpdates()
        lastCheck = Math.max(System.fileModified("/var/lib/apt/periodic/update-success-stamp"),
                             System.fileModified("/var/lib/apt/lists/partial"))
        lastInstall = System.fileModified("/var/log/apt/history.log")
        System.execAsync("updates:list", "apt", ["list", "--upgradable"])
    }
    function ago(ms) {
        if (ms <= 0)
            return "nunca"
        const d = new Date(ms)
        const days = Math.floor((Date.now() - ms) / 86400000)
        if (days <= 0)
            return "hoy a las " + Qt.formatTime(d, "HH:mm")
        if (days === 1)
            return "ayer"
        if (days < 30)
            return "hace " + days + " días"
        return "el " + Qt.formatDate(d, "d 'de' MMMM 'de' yyyy")
    }

    Component.onCompleted: Qt.callLater(refresh)
    Connections {
        target: System
        function onTaskDone(tag, ok, output) {
            if (tag === "updates:auto") {
                root.autoUpd = System.autoUpdates()
                root.savingAuto = false
                if (ok)
                    toast.show(root.wantedAuto ? "Actualizaciones automáticas activadas"
                                               : "Actualizaciones automáticas desactivadas")
                else
                    toast.show("No se pudo cambiar: " + (output || "autorización denegada"))
                return
            }
            if (tag !== "updates:list")
                return
            const names = []
            for (const line of output.split("\n")) {
                // «paquete/suite versión arquitectura [actualizable desde: …]»
                const m = /^([^\/\s]+)\/\S+\s+\S+/.exec(line)
                if (m && line.indexOf("[") > 0)
                    names.push(m[1])
            }
            root.pendingNames = names
            root.pending = ok ? names.length : -1
        }
    }

    Column {
        x: 32
        y: 4
        width: root.width - 64
        spacing: 16

        Rectangle {
            width: parent.width
            height: 118
            radius: Theme.radiusCard
            color: Theme.c.surface
            border.width: 1
            border.color: Theme.c.border

            IconTile {
                id: statusIcon
                anchors.left: parent.left
                anchors.leftMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                icon: root.pending > 0 ? "download" : "circle-check-big"
                tileColor: root.pending > 0 ? "#e8702a" : "#4caf50"
                size: 52
                plain: true
            }
            Column {
                anchors.left: statusIcon.right
                anchors.leftMargin: 16
                anchors.right: updateButton.left
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Text {
                    width: parent.width
                    text: root.pending < 0 ? "Comprobando paquetes…"
                          : root.pending === 0 ? "El sistema está al día"
                          : root.pending === 1 ? "1 actualización disponible"
                          : root.pending + " actualizaciones disponibles"
                    font.pixelSize: 18
                    color: Theme.c.text
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    visible: root.pending > 0
                    text: root.pendingNames.slice(0, 4).join(", ") + (root.pendingNames.length > 4 ? " y " + (root.pendingNames.length - 4) + " más" : "")
                    font.pixelSize: 13
                    color: Theme.c.textDim
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    text: "Última comprobación: " + root.ago(root.lastCheck) + " · última instalación: " + root.ago(root.lastInstall)
                    font.pixelSize: 13
                    color: Theme.c.textDim
                    elide: Text.ElideRight
                }
            }
            ActionButton {
                id: updateButton
                anchors.right: parent.right
                anchors.rightMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                text: root.pending > 0 ? "Actualizar" : "Buscar actualizaciones"
                variant: "primary"
                icon: "download"
                onClicked: System.launchDetached("dylanos-store", ["--mode", "Update"])
            }
        }

        Text {
            width: parent.width
            text: "Las actualizaciones se descargan e instalan desde DylanOS Store, que usa PackageKit, Flatpak y AppStream."
            font.pixelSize: 12
            color: Theme.c.textDim
            wrapMode: Text.WordWrap
        }

        Text { text: "Opciones"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "shield"
                title: "Instalar actualizaciones automáticamente"
                desc: root.autoUpd.available === true
                      ? "Seguridad y correcciones de Debian en segundo plano (unattended-upgrades)"
                      : "unattended-upgrades no está instalado en el sistema"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.autoUpd.available === true
                    on: root.autoUpd.enabled === true
                    busy: root.savingAuto
                    onToggled: function (v) {
                        root.savingAuto = true
                        root.wantedAuto = v
                        System.setAutoUpdates(v)
                    }
                }
                BadgePill {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.autoUpd.available !== true
                    text: "No disponible"
                    tone: Theme.c.textDim
                }
            }
            RowItem {
                width: parent.width
                icon: "hard-drive"
                title: "Copias de seguridad"
                desc: root.kup ? "Kup copia tus carpetas a un disco externo o a otra carpeta de forma periódica"
                               : "No hay ninguna herramienta de copias instalada"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.kup
                    text: "Configurar"
                    onClicked: System.openKcm(["kcm_kup"])
                }
                BadgePill {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.kup
                    text: "No disponible"
                    tone: Theme.c.textDim
                }
            }
        }
    }

    Toast { id: toast; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 70 }
}
