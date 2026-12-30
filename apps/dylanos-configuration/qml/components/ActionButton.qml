import QtQuick
import org.dylanos.configuration

// Botón genérico del prototipo: primary, ghost y danger.
Rectangle {
    id: root
    property string text: ""
    property string icon: ""
    property string variant: "ghost"
    property bool enabled2: true

    signal clicked()

    readonly property bool primary: variant === "primary"
    readonly property bool danger: variant === "danger"
    // El rojo de peligro es fijo: no sigue el color de énfasis.
    readonly property color foreground: primary ? Theme.accentText : (danger ? Theme.c.negative : Theme.c.text)

    width: row.implicitWidth + (icon !== "" ? 34 : 28)
    height: 32
    radius: 16
    enabled: enabled2
    activeFocusOnTab: enabled2
    Keys.onSpacePressed: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: clicked()
    color: primary ? (mouse.pressed ? Theme.accentPressed : mouse.containsMouse ? Theme.accentStrong : Theme.accent)
                   : danger ? (mouse.containsMouse ? Qt.rgba(Theme.c.negative.r, Theme.c.negative.g, Theme.c.negative.b, 0.12) : "transparent")
                            : (mouse.containsMouse ? Theme.c.surfaceHover : Theme.c.surfaceStrong)
    border.width: 1
    border.color: primary ? (mouse.containsMouse ? Theme.accentStrong : "transparent")
                          : danger ? Qt.rgba(Theme.c.negative.r, Theme.c.negative.g, Theme.c.negative.b, 0.5)
                                   : Theme.c.border
    opacity: enabled2 ? 1.0 : Theme.disabledOpacity
    scale: mouse.pressed ? 0.97 : 1.0
    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }

    FocusRing {}

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        LucideIcon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.icon !== ""
            name: root.icon
            color: root.foreground
            size: 15
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            font.pixelSize: 14
            font.weight: root.primary ? Font.Medium : Font.Normal
            color: root.foreground
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
