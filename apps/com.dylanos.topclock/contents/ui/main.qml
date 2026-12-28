import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root
    property date now: new Date()
    function clockLabel(date) {
        const days = ["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"]
        const months = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"]
        return days[date.getDay()] + ", " + date.getDate() + " de " + months[date.getMonth()]
            + "  ·  " + Qt.formatTime(date, "HH:mm")
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    // Tamaño de la referencia (1920x1080) a escala de la pantalla detectada.
    readonly property real escala: Screen.width > 0 && Screen.height > 0
        ? Math.max(0.4, Math.min(2, Math.min(Screen.width / 1920, Screen.height / 1080))) : 1
    Layout.minimumWidth: Math.round(192 * escala)
    Layout.preferredWidth: Math.round(218 * escala)
    Layout.maximumWidth: Math.round(252 * escala)
    Layout.fillHeight: true
    compactRepresentation: clockContent
    fullRepresentation: clockContent

    Component {
        id: clockContent

        Item {
            implicitWidth: clockText.implicitWidth + 24
            implicitHeight: parent ? parent.height : 32

            Text {
                id: clockText
                anchors.centerIn: parent
                text: root.clockLabel(root.now)
                color: "#FFFFFF"
                font.family: "Inter"
                font.pixelSize: Math.max(10, Math.round(13 * root.escala))
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
}
