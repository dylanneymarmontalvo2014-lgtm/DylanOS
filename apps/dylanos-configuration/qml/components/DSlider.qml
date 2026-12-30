import QtQuick
import org.dylanos.configuration

// Deslizador del prototipo: pista 6px, relleno de acento y perilla blanca.
Item {
    id: root
    property real value: 0
    property real minimum: 0
    property real maximum: 100
    property string suffix: "%"
    property bool showValue: false
    // Unidad de la etiqueta: por defecto un porcentaje del recorrido.
    property var format: function (v) {
        return Math.round(root.maximum > root.minimum
                          ? (v - root.minimum) / (root.maximum - root.minimum) * 100 : 0) + root.suffix
    }
    signal moved(real value)
    signal released(real value)

    // Mientras se arrastra (y hasta que el sistema confirme) la perilla sigue
    // al puntero aunque `value` venga de un dato que se recarga más tarde.
    property bool _dragging: false
    property real _dragValue: 0
    property real _lastEmitted: NaN
    readonly property real shown: _dragging || pendingTimer.running ? _dragValue : value
    Timer { id: pendingTimer; interval: 1500 }
    readonly property int motionDuration: CrimsonGlass.effectiveEffects.animations
                                          ? Math.min(180, CrimsonGlass.settings.animationDuration)
                                          : 0

    property string accessibleName: ""

    width: 200
    height: 24
    opacity: enabled ? 1.0 : Theme.disabledOpacity
    activeFocusOnTab: true
    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)
    Keys.onDownPressed: step(-1)
    Keys.onUpPressed: step(1)
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Home) { setTo(minimum); event.accepted = true }
        else if (event.key === Qt.Key_End) { setTo(maximum); event.accepted = true }
    }
    Accessible.role: Accessible.Slider
    Accessible.name: accessibleName
    Accessible.description: format(shown)
    function step(direction) {
        const delta = Math.max(1, Math.round((maximum - minimum) / 20))
        setTo(shown + direction * delta)
    }
    function setTo(target) {
        const next = Math.max(minimum, Math.min(maximum, target))
        _dragValue = next
        pendingTimer.restart()
        moved(next)
        released(next)
    }

    readonly property real trackWidth: showValue ? width - 56 : width
    readonly property real pct: maximum > minimum
                                ? Math.max(0, Math.min(1, (shown - minimum) / (maximum - minimum))) : 0

    Text {
        visible: root.showValue
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 44
        horizontalAlignment: Text.AlignRight
        text: root.format(root.shown)
        font.pixelSize: 13
        color: Theme.c.textDim
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: root.trackWidth
        height: 6
        radius: 3
        color: Theme.c.track
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: root.trackWidth * root.pct
        height: 6
        radius: 3
        color: Theme.accent
        Behavior on width { NumberAnimation { duration: dragArea.pressed ? 0 : root.motionDuration; easing.type: Easing.OutCubic } }
    }
    Rectangle {
        property real size: dragArea.pressed || dragArea.containsMouse || root.activeFocus ? 20 : 16
        anchors.verticalCenter: parent.verticalCenter
        x: (root.trackWidth - 16) * root.pct - (size - 16) / 2
        width: size
        height: size
        radius: size / 2
        color: "#ffffff"
        border.width: 1
        border.color: Theme.glassBorder
        Behavior on x { NumberAnimation { duration: dragArea.pressed ? 0 : root.motionDuration; easing.type: Easing.OutCubic } }
        Behavior on size { NumberAnimation { duration: Math.min(root.motionDuration, Theme.durationFast) } }

        FocusRing { shown: root.activeFocus }

        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 3 }
            height: 1
            color: Theme.glassSpecular
            opacity: 0.75
        }
    }
    MouseArea {
        id: dragArea
        x: -6
        y: -6
        width: root.trackWidth + 12
        height: parent.height + 12
        cursorShape: Qt.PointingHandCursor
        enabled: root.enabled
        hoverEnabled: true
        onPressed: (mouse) => { root._dragging = true; apply(mouse) }
        onPositionChanged: (mouse) => { if (pressed) apply(mouse) }
        onReleased: {
            root._dragging = false
            pendingTimer.restart()
            root.released(root._dragValue)
        }
        onCanceled: { root._dragging = false; pendingTimer.restart() }
        function apply(mouse) {
            const frac = Math.max(0, Math.min(1, (mouse.x - 6) / root.trackWidth));
            const v = Math.round(root.minimum + frac * (root.maximum - root.minimum));
            root._dragValue = v
            if (v !== root._lastEmitted) {
                root._lastEmitted = v
                root.moved(v)
            }
        }
    }
}
