// Pie de estado: punto pulsante + texto, y versión real de la app.
import QtQuick
import org.dylanos.process

Rectangle {
    id: footer

    implicitHeight: Theme.footerHeight
    color: Theme.surfaceColor

    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: 1
        color: Theme.border
    }

    Row {
        anchors.left: parent.left
        anchors.leftMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        Rectangle {
            id: dot
            width: 7
            height: 7
            radius: 999
            color: Theme.success
            anchors.verticalCenter: parent.verticalCenter

            // Sin pulso: una animación infinita en una ventana Qt Quick obliga
            // a repintar TODO el fotograma a la frecuencia del compositor para
            // siempre. Medido en la ISO del 2026-12-11 (QEMU, llvmpipe): con el
            // pulso, dylanos-process consumía ~265 % de un núcleo en reposo;
            // sin él, el coste pasa a ser el de los refrescos de 1,4 s.
        }

        Text {
            text: qsTr("Sistema en funcionamiento")
            color: Theme.textTertiary
            font.family: Theme.uiFont
            font.pixelSize: 12
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    Text {
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        text: qsTr("DylanOS Process v%1").arg(Qt.application.version)
        color: Theme.textTertiary
        font.family: Theme.uiFont
        font.pixelSize: 12
    }
}
