import QtQuick
import org.dylanos.configuration

// Anillo de foco de teclado: rodea al padre por fuera, sin alterar su tamaño.
// Solo aparece con foco activo (Tab), no al pulsar con el ratón.
Rectangle {
    property real baseRadius: parent && parent.radius !== undefined ? parent.radius : Theme.radiusControl
    property bool shown: parent ? parent.activeFocus : false

    readonly property int outset: Theme.focusRingGap + Theme.focusRingWidth
    anchors.fill: parent
    anchors.margins: -outset
    radius: baseRadius + outset
    color: "transparent"
    border.width: Theme.focusRingWidth
    border.color: Theme.focusRing
    visible: shown
}
