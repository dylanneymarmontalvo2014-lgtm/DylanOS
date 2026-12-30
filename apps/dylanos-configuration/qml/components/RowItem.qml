import QtQuick
import org.dylanos.configuration

// Fila del prototipo: icono opcional, título/desc y controles alineados a la
// derecha. El texto ocupa todo el ancho libre (hasta dos líneas de detalle)
// en lugar de cortarse a un ancho fijo.
Rectangle {
    id: root
    property string icon: ""
    property color iconColor: Theme.accent
    property string title: ""
    property string desc: ""
    property bool last: false
    default property alias content: contentHost.data

    width: parent ? parent.width : 0
    height: Math.max(64, textBlock.implicitHeight + 28)
    color: mouse.containsMouse && root.enabled ? Theme.c.surfaceHover : "transparent"

    IconTile {
        id: iconTile
        anchors.left: parent.left
        anchors.leftMargin: 20
        anchors.verticalCenter: parent.verticalCenter
        visible: root.icon !== ""
        icon: root.icon
        tileColor: root.iconColor
        size: 36
        plain: true
    }

    Column {
        id: textBlock
        anchors.left: iconTile.visible ? iconTile.right : parent.left
        anchors.leftMargin: iconTile.visible ? 16 : 20
        anchors.right: contentHost.left
        anchors.rightMargin: contentHost.width > 0 ? 16 : 0
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        // Los controles se atenúan solos; aquí solo el texto de la fila.
        opacity: root.enabled ? 1.0 : Theme.disabledOpacity
        Text {
            width: parent.width
            visible: root.title !== ""
            text: root.title
            font.pixelSize: 15
            color: Theme.c.text
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            visible: root.desc !== ""
            text: root.desc
            font.pixelSize: 13
            color: Theme.c.textDim
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
    }

    // Row: varios controles en una misma fila quedan uno junto a otro (antes
    // se apilaban en x = 0 y se tapaban). Altura fija de banda de control
    // (40px, la del prototipo) para que el verticalCenter de los hijos no
    // forme un bucle de bindings con la altura.
    Row {
        id: contentHost
        anchors.right: parent.right
        anchors.rightMargin: 20
        anchors.verticalCenter: parent.verticalCenter
        height: 40
        spacing: 10
        layoutDirection: Qt.LeftToRight
    }

    Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 1
        visible: !root.last
        color: Theme.c.border
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: false
    }
}
