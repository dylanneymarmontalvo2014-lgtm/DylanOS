import QtQuick
import org.dylanos.configuration

// Interruptor del prototipo: pista 52x30, perilla 24x24.
// Responde al clic al momento (estado optimista) aunque el valor real llegue
// después o venga de una función no reactiva; si el sistema confirma otro
// valor o la acción falla, vuelve a mostrar el estado real.
Rectangle {
    id: root
    property bool on: false
    property bool busy: false
    signal toggled(bool value)

    property bool _pending: false
    property bool _pendingValue: false
    readonly property bool shown: _pending ? _pendingValue : on
    onOnChanged: _pending = false
    // Al terminar una operación en curso se vuelve a mostrar el valor real.
    onBusyChanged: if (!busy) _pending = false
    Connections {
        target: System
        function onActionFailed() { root._pending = false }
    }
    readonly property int motionDuration: CrimsonGlass.effectiveEffects.animations
                                          ? Math.min(180, CrimsonGlass.settings.animationDuration)
                                          : 0

    property string accessibleName: ""
    function flip() {
        if (!enabled || busy)
            return
        _pendingValue = !shown
        _pending = true
        toggled(_pendingValue)
    }

    width: 52
    height: 30
    opacity: enabled ? (busy ? 0.6 : 1.0) : Theme.disabledOpacity
    activeFocusOnTab: true
    Keys.onSpacePressed: flip()
    Keys.onReturnPressed: flip()
    Keys.onEnterPressed: flip()
    Accessible.role: Accessible.CheckBox
    Accessible.name: accessibleName
    Accessible.checkable: true
    Accessible.checked: shown
    radius: 15
    color: shown ? (hover.hovered ? Theme.accentStrong : Theme.accent)
                 : (hover.hovered ? Qt.rgba(Theme.c.track.r, Theme.c.track.g, Theme.c.track.b, Theme.c.track.a + 0.08)
                                  : Theme.c.track)
    border.width: 1
    border.color: shown ? Theme.glassBorder : Theme.c.border
    Behavior on color { ColorAnimation { duration: root.motionDuration } }
    Behavior on border.color { ColorAnimation { duration: root.motionDuration } }

    HoverHandler { id: hover; enabled: root.enabled && !root.busy }
    FocusRing {}

    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 2 }
        height: 1
        radius: 1
        color: Theme.glassSpecular
        opacity: root.shown ? 0.32 : 0.12
    }

    Rectangle {
        width: 24
        height: 24
        radius: 12
        color: "#ffffff"
        border.width: 1
        border.color: Theme.glassSpecular
        anchors.verticalCenter: parent.verticalCenter
        x: root.shown ? parent.width - width - 3 : 3
        Behavior on x { NumberAnimation { duration: root.motionDuration; easing.type: Easing.OutCubic } }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled && !root.busy
        cursorShape: Qt.PointingHandCursor
        onClicked: root.flip()
    }
}
