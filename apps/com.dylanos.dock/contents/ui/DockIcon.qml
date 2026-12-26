import QtQuick
import org.kde.kirigami as Kirigami
import "DockMotion.js" as Motion

Item {
    id: visual

    property alias source: icon.source
    required property Item dockRow
    property bool pressed: false
    property bool focused: false
    property bool crimson: true

    readonly property real influence: Motion.influence(dockRow.pointerX,
        parent.x + parent.width / 2, dockRow.pitch,
        dockRow.motionEnabled ? dockRow.magnification : 0)
    property real pressScale: pressed && dockRow.motionEnabled ? 0.94 : 1

    width: dockRow.iconSize
    height: width
    transformOrigin: Item.Bottom
    scale: width > 0 ? (1 + (dockRow.hoverSize / width - 1) * influence) * pressScale : 1

    Behavior on pressScale {
        enabled: visual.dockRow.motionEnabled
        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -2
        radius: width * 0.23
        antialiasing: true
        color: "#18DC143C"
        border.color: "#70FFB2C2"
        opacity: visual.focused ? 1 : visual.pressed && visual.crimson ? 0.30 : 0
    }

    Kirigami.Icon {
        id: icon
        // Renderizar al tamaño máximo y reducir en reposo evita que el
        // zoom agrande una textura pequeña y pierda nitidez.
        width: Math.max(visual.width, visual.dockRow.hoverSize)
        height: width
        anchors.centerIn: parent
        scale: width > 0 ? visual.width / width : 1
        smooth: true
        roundToIconSize: false
    }
}
