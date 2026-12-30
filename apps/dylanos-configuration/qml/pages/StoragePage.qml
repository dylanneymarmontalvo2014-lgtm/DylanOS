import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Almacenamiento: todos los discos montados (QStorageInfo), tamaño real de
// la papelera y de la caché de APT (du) y limpieza con confirmación. Las
// operaciones lentas o con autorización son asíncronas y avisan del resultado.
ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    property var state: ({})
    property var volumes: []
    property string trashSize: ""
    property string aptSize: ""
    property bool cleaningApt: false
    property bool lowSpaceWarning: true

    readonly property string trashPath: System.homePath() + "/.local/share/Trash"

    function refresh() {
        state = System.storage()
        volumes = System.volumes()
        System.execAsync("storage:du", "du", ["-sb", trashPath, "/var/cache/apt/archives"])
        lowSpaceWarning = System.configString("freespacenotifierrc", "General", "enableNotification") !== "false"
    }
    function human(bytes) {
        if (bytes < 1024 * 1024)
            return Math.round(bytes / 1024) + " KB"
        if (bytes < 1024 * 1024 * 1024)
            return Math.round(bytes / 1024 / 1024) + " MB"
        return (bytes / 1024 / 1024 / 1024).toFixed(1) + " GB"
    }
    function usedPct(v) { return v.totalGb > 0 ? Math.round((v.totalGb - v.freeGb) / v.totalGb * 100) : 0 }

    Component.onCompleted: Qt.callLater(refresh)
    Connections {
        target: System
        function onTaskDone(tag, ok, output) {
            if (tag === "storage:du") {
                // du termina con error si una ruta no existe (papelera nunca usada),
                // pero igualmente imprime las que sí pudo medir.
                root.trashSize = "0 KB"
                root.aptSize = "0 KB"
                for (const line of output.split("\n")) {
                    const m = /^(\d+)\s+(.+)$/.exec(line.trim())
                    if (!m)
                        continue
                    if (m[2] === root.trashPath)
                        root.trashSize = root.human(parseInt(m[1], 10))
                    else if (m[2].indexOf("/var/cache/apt") === 0)
                        root.aptSize = root.human(parseInt(m[1], 10))
                }
            } else if (tag === "storage:apt") {
                root.cleaningApt = false
                toast.show(ok ? "Caché de paquetes vaciada" : ("No se pudo limpiar: " + (output || "autorización denegada")))
                root.refresh()
            }
        }
    }

    Column {
        id: col
        x: 32
        y: 4
        width: root.width - 64
        spacing: 16

        Rectangle {
            width: parent.width
            height: 150
            radius: Theme.radiusCard
            color: Theme.c.surface
            border.width: 1
            border.color: Theme.c.border

            Column {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 12
                // Los hijos de un Row no pueden usar anchors horizontales:
                // Item + dos Texts anclados mantiene el layout original.
                Item {
                    width: parent.width
                    height: freeText.implicitHeight
                    Text {
                        id: freeText
                        text: (root.state.freeGb || 0) + " GB disponibles"
                        font.pixelSize: 22
                        color: Theme.c.text
                    }
                    Text {
                        anchors.baseline: freeText.baseline
                        anchors.right: parent.right
                        text: (root.state.usedGb || 0) + " GB usados de " + (root.state.totalGb || 0) + " GB"
                        font.pixelSize: 13
                        color: Theme.c.textDim
                    }
                }
                Meter {
                    width: parent.width
                    pct: root.state.totalGb ? (root.state.usedGb / root.state.totalGb) * 100 : 0
                }
                Text {
                    text: "Disco del sistema · " + (root.state.device || "/") + " · " + (root.state.filesystem || "")
                    font.pixelSize: 13
                    color: Theme.c.textDim
                }
            }
        }

        Text { text: "Discos"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            Repeater {
                model: root.volumes
                delegate: RowItem {
                    required property var modelData
                    required property int index
                    width: parent.width
                    icon: "hard-drive"
                    iconColor: root.usedPct(modelData) >= 90 ? "#e8702a" : Theme.accent
                    title: modelData.name + (modelData.readOnly ? " (solo lectura)" : "")
                    desc: modelData.path + " · " + modelData.filesystem + " · " + modelData.freeGb + " GB libres de " + modelData.totalGb + " GB"
                    last: index === root.volumes.length - 1
                    Meter {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 120
                        pct: root.usedPct(modelData)
                        barColor: root.usedPct(modelData) >= 90 ? "#e8702a" : Theme.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40
                        text: root.usedPct(modelData) + "%"
                        font.pixelSize: 13
                        color: Theme.c.textDim
                        horizontalAlignment: Text.AlignRight
                    }
                    ActionButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Abrir"
                        icon: "folder-open"
                        onClicked: System.launchDetached("dylanos-explorer", [modelData.path])
                    }
                }
            }
        }

        Text { text: "Limpieza"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "trash-2"
                title: "Papelera"
                desc: root.trashSize === "" ? "Calculando…" : "Ocupa " + root.trashSize
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Vaciar"
                    variant: "danger"
                    enabled2: root.trashSize !== "0 KB"
                    onClicked: trashDialog.open()
                }
            }
            RowItem {
                width: parent.width
                icon: "package"
                title: "Caché de paquetes (APT)"
                desc: (root.aptSize === "" ? "Calculando…" : "Ocupa " + root.aptSize) + " · paquetes ya instalados que se pueden volver a descargar"
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.cleaningApt ? "Limpiando…" : "Limpiar"
                    enabled2: !root.cleaningApt
                    onClicked: {
                        root.cleaningApt = true
                        System.execAsync("storage:apt", "pkexec", ["apt-get", "clean"])
                    }
                }
            }
            RowItem {
                width: parent.width
                icon: "bell"
                title: "Avisar cuando quede poco espacio"
                desc: "Notificación al bajar del 5 % libre en la carpeta personal"
                last: true
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    on: root.lowSpaceWarning
                    onToggled: function (v) {
                        System.writeConfig("freespacenotifierrc", "General", "enableNotification", v ? "true" : "false")
                        root.lowSpaceWarning = v
                    }
                }
            }
        }
    }

    Dlg {
        id: trashDialog
        title: "¿Vaciar la papelera?"
        Text {
            width: parent.width
            text: "Se eliminarán definitivamente " + root.trashSize + " de archivos. Esta acción no se puede deshacer."
            font.pixelSize: 14
            color: Theme.c.textDim
            wrapMode: Text.WordWrap
        }
        actions: [
            ActionButton {
                text: "Cancelar"
                onClicked: trashDialog.close()
            },
            ActionButton {
                text: "Vaciar papelera"
                variant: "primary"
                onClicked: {
                    trashDialog.close()
                    if (System.emptyTrash())
                        toast.show("Papelera vaciada")
                    else
                        toast.show("No se pudo vaciar: " + System.lastError())
                    root.refresh()
                }
            }
        ]
    }

    Toast { id: toast; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 70 }
}
