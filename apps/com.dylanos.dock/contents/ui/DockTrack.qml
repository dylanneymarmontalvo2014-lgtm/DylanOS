import QtQuick

// Fila compartida por el dock real y la vista de QA. Las celdas mantienen
// geometría estable; solo se transforma la imagen, sin relayout por fotograma.
Row {
    id: track
    required property real iconSize
    required property real hoverSize
    required property real slotWidth
    property real iconBottomMargin: 16
    property bool motionEnabled: true
    readonly property real pitch: slotWidth + spacing
    property real pointerX: 0
    property real magnification: pointer.hovered && motionEnabled ? 1 : 0

    HoverHandler {
        id: pointer
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onPointChanged: {
            if (hovered)
                track.pointerX = point.position.x
        }
        onHoveredChanged: {
            if (hovered)
                track.pointerX = point.position.x
        }
    }
    Behavior on magnification {
        enabled: track.motionEnabled
        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
    }
}
