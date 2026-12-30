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

    width: 52
    height: 30
    opacity: enabled ? (busy ? 0.6 : 1.0) : 0.4
    activeFocusOnTab: true
    Keys.onSpacePressed: if (enabled && !busy) { _pendingValue = !shown; _pending = true; toggled(_pendingValue) }
    radius: 15
    color: shown ? Theme.accent : Theme.c.track
    border.width: 1
    border.color: shown ? Theme.glassBorder : Theme.c.border
    Behavior on color { ColorAnimation { duration: root.motionDuration } }
    Behavior on border.color { ColorAnimation { duration: root.motionDuration } }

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
        onClicked: {
            const next = !root.shown
            root._pendingValue = next
            root._pending = true
            root.toggled(next)
        }
    }
}
