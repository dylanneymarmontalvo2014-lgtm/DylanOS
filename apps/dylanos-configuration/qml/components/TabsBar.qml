import QtQuick
import org.dylanos.configuration

// Pestañas de píldoras (Personalización, Aplicaciones, Gaming).
// Flow en lugar de Row: con muchas pestañas (Gaming tiene 7) se envuelven
// a una segunda línea en ventanas estrechas en vez de desbordar.
// Con foco, las flechas izquierda/derecha cambian de pestaña.
Flow {
    id: root
    property string value: ""
    property var tabs: []
    signal picked(string value)

    property bool _focusFollows: false
    function move(direction) {
        const index = tabs.indexOf(value)
        const next = Math.max(0, Math.min(tabs.length - 1, index + direction))
        if (next === index)
            return
        _focusFollows = true
        picked(tabs[next])
    }

    spacing: 6
    Repeater {
        model: root.tabs
        delegate: Rectangle {
            id: tab
            required property var modelData
            property bool active: modelData === root.value
            width: label.implicitWidth + 32
            height: 36
            radius: 18
            color: active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                          : mouse.containsMouse ? Theme.c.surfaceHover : Theme.c.surface
            border.width: 1
            border.color: active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55) : Theme.c.border
            activeFocusOnTab: active
            onActiveChanged: if (active && root._focusFollows) { root._focusFollows = false; forceActiveFocus() }
            Keys.onLeftPressed: root.move(-1)
            Keys.onRightPressed: root.move(1)
            Accessible.role: Accessible.PageTab
            Accessible.name: modelData
            Accessible.selected: active
            Behavior on color { ColorAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }

            Text {
                id: label
                anchors.centerIn: parent
                text: tab.modelData
                font.pixelSize: 14
                font.weight: tab.active ? Font.Medium : Font.Normal
                color: tab.active ? Theme.c.text : Theme.c.textDim
            }
            FocusRing {}
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.picked(tab.modelData)
            }
        }
    }
}
