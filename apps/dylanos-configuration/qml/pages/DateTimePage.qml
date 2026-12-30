import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Hora e idioma: zona horaria, NTP y hora manual reales (timedatectl, que
// pide autorización a polkit sin bloquear la ventana); idioma y teclado
// muestran la configuración actual y abren su módulo nativo.
ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    property var state: ({})
    property date now: new Date()
    property var zones: []
    property bool busy: false

    readonly property string language: {
        const lang = System.configString("plasma-localerc", "Translations", "LANGUAGE")
                     || System.configString("plasma-localerc", "Formats", "LANG")
                     || System.env("LANG")
        return (lang || "").split(":")[0].split(".")[0] || "—"
    }
    readonly property string layouts: {
        const list = System.configString("kxkbrc", "Layout", "LayoutList")
        return list ? list.split(",").join(", ").toUpperCase() : ""
    }

    function refresh() { state = System.dateTime() }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }
    Component.onCompleted: {
        refresh()
        Qt.callLater(function () { root.zones = System.timezones() })
    }
    Connections {
        target: System
        function onTaskDone(tag, ok, output) {
            if (!tag.toString().startsWith("datetime:"))
                return
            root.refresh()
            root.busy = false
            if (!ok)
                toast.show("No se pudo aplicar: " + (output || "autorización denegada"))
            else if (tag === "datetime:tz")
                toast.show("Zona horaria actualizada")
            else if (tag === "datetime:set")
                toast.show("Fecha y hora actualizadas")
            root.now = new Date()
        }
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

            Column {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 24
                spacing: 4
                Text {
                    text: Qt.formatTime(root.now, Qt.locale().timeFormat(Locale.LongFormat).indexOf("AP") >= 0
                                                  || Qt.locale().timeFormat(Locale.LongFormat).indexOf("ap") >= 0
                                                  ? "hh:mm:ss ap" : "HH:mm:ss")
                    font.pixelSize: 34
                    font.weight: Font.Light
                    color: Theme.c.text
                }
                Text {
                    text: Qt.formatDate(root.now, "dddd, d 'de' MMMM 'de' yyyy") + (root.state.timezone ? " · " + root.state.timezone : "")
                    font.pixelSize: 14
                    color: Theme.c.textDim
                }
            }
        }

        Text { text: "Fecha y hora"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "clock"
                title: "Establecer la hora automáticamente"
                desc: "Sincroniza con servidores de hora de Internet (NTP)"
                DToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: root.state.available === true
                    busy: root.busy
                    on: root.state.ntp === true
                    onToggled: function (v) {
                        root.busy = true
                        System.setNtp(v)
                    }
                }
            }
            RowItem {
                width: parent.width
                visible: root.state.ntp === false
                title: "Ajustar fecha y hora"
                desc: "Solo con la sincronización automática desactivada"
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Cambiar"
                    onClicked: setTimeDialog.openNow()
                }
            }
            RowItem {
                width: parent.width
                icon: "globe"
                title: "Zona horaria"
                last: true
                DSelect {
                    anchors.verticalCenter: parent.verticalCenter
                    menuWidth: 300
                    searchable: true
                    enabled: root.state.available === true && !root.busy
                    value: root.state.timezone || ""
                    options: root.zones
                    onPicked: function (v) {
                        root.busy = true
                        System.setTimezone(v)
                    }
                }
            }
        }

        Text { text: "Idioma y región"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "languages"
                title: "Idioma y formatos"
                desc: "Actual: " + root.language + " · fechas, números y moneda"
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Cambiar"
                    // kcm_locale no existe en Plasma 6: la región, el formato y el
                    // idioma se gestionan en kcm_regionandlang.
                    onClicked: System.openKcm(["kcm_regionandlang"])
                }
            }
            RowItem {
                width: parent.width
                icon: "keyboard"
                title: "Distribución del teclado"
                desc: root.layouts !== "" ? "Actual: " + root.layouts : "La del sistema"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Cambiar"
                    onClicked: System.openKcm(["kcm_keyboard"])
                }
            }
        }
    }

    Dlg {
        id: setTimeDialog
        function openNow() {
            dateInput.text = Qt.formatDateTime(new Date(), "yyyy-MM-dd HH:mm")
            open()
            dateInput.forceActiveFocus()
        }
        readonly property bool valid: /^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$/.test(dateInput.text)
                                      && !isNaN(Date.parse(dateInput.text.replace(" ", "T")))
        function submit() {
            if (!valid)
                return
            close()
            root.busy = true
            System.execAsync("datetime:set", "timedatectl", ["set-time", dateInput.text + ":00"])
        }
        title: "Ajustar fecha y hora"
        Text {
            width: parent.width
            text: "Formato AAAA-MM-DD HH:MM (24 horas)."
            font.pixelSize: 14
            color: Theme.c.textDim
        }
        Rectangle {
            width: parent.width
            height: 40
            radius: Theme.radiusControl
            color: Theme.c.field
            border.width: 1
            border.color: dateInput.activeFocus ? Theme.accent : Theme.c.border
            TextInput {
                id: dateInput
                anchors.fill: parent
                anchors.margins: 10
                color: Theme.c.text
                font.pixelSize: 14
                inputMask: "9999-99-99 99:99"
                Keys.onReturnPressed: setTimeDialog.submit()
                Keys.onEnterPressed: setTimeDialog.submit()
            }
        }
        actions: [
            ActionButton {
                text: "Cancelar"
                onClicked: setTimeDialog.close()
            },
            ActionButton {
                text: "Aplicar"
                variant: "primary"
                enabled2: setTimeDialog.valid
                onClicked: setTimeDialog.submit()
            }
        ]
    }

    Toast { id: toast; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 70 }
}
