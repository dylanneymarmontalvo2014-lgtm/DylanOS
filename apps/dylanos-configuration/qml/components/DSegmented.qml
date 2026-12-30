import QtQuick
import org.dylanos.configuration

// Grupo segmentado del prototipo: píldoras dentro de un campo redondeado.
Rectangle {
    id: root
    property string value: ""
    property var options: []
    signal picked(string value)

    property string _pending: ""
    readonly property string shown: _pending !== "" ? _pending : value
    onValueChanged: _pending = ""
    Connections {
        target: System
        function onActionFailed() { root._pending = "" }
    }

    function choose(option) {
        if (option === shown)
            return
        _pending = option
        picked(option)
    }
    function move(direction) {
        const index = options.indexOf(shown)
        const next = Math.max(0, Math.min(options.length - 1, index + direction))
        choose(options[next])
    }

    width: row.implicitWidth + 8
    height: 38
    radius: Theme.radiusTile
    color: Theme.c.field
    border.width: 1
    border.color: Theme.c.border
    activeFocusOnTab: true
    Keys.onLeftPressed: move(-1)
    Keys.onRightPressed: move(1)
    Accessible.role: Accessible.RadioButton
    Accessible.name: shown
    FocusRing {}

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4
        Repeater {
            model: root.options
            delegate: Rectangle {
                required property var modelData
                property bool active: modelData === root.shown
                width: label.implicitWidth + 28
                height: 30
                radius: 8
                color: active ? Theme.accent : segmentMouse.containsMouse ? Theme.c.surfaceHover : "transparent"
                Behavior on color { ColorAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }
                Text {
                    id: label
                    anchors.centerIn: parent
                    text: modelData
                    font.pixelSize: 13
                    font.weight: parent.active ? Font.Medium : Font.Normal
                    color: parent.active ? Theme.accentText : Theme.c.textDim
                }
                MouseArea {
                    id: segmentMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.choose(modelData)
                }
            }
        }
    }
}
