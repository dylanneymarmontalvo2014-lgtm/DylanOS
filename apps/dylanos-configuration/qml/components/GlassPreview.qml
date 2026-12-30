import QtQuick
import org.dylanos.configuration

// Vista previa del material: escritorio en miniatura con barra superior,
// ventana, menú y dock. Cada superficie usa la opacidad efectiva que calcula
// CrimsonGlassService (la misma que se escribe en el tema de Plasma), así que
// lo que se ve aquí responde a cada control de la página. El desenfoque del
// compositor no se reproduce: su estado se indica fuera de la vista previa.
Item {
    id: root
    property var settings: ({})
    property var effects: ({})

    function numberValue(key, fallback) {
        return settings && settings[key] !== undefined ? Number(settings[key]) : fallback
    }
    function effectValue(key, fallback) {
        return effects && effects[key] !== undefined ? Number(effects[key]) : fallback
    }

    // Sin Crimson Glass las superficies vuelven al material opaco del tema.
    readonly property bool glass: effects && effects.enabled === true
    readonly property real panelAlpha: glass ? effectValue("panelOpacity", 29) / 100 : 0.96
    readonly property real dockAlpha: glass ? effectValue("dockOpacity", 34) / 100 : 0.96
    readonly property real menuAlpha: glass ? effectValue("menuOpacity", 77) / 100 : 0.96
    readonly property real decorationAlpha: glass ? 0.52 : 1.0
    readonly property real specularAlpha: effectValue("reflectionOpacity", 19) / 100
    readonly property real shadowAlpha: effectValue("shadowOpacity", 54) / 100
    readonly property int materialRadius: numberValue("cornerRadius", 18)
    readonly property int motionDuration: effects && effects.animations
                                         ? numberValue("animationDuration", 180) : 0
    readonly property real s: width / 470
    readonly property color fill: Theme.tokens.glassFill

    implicitWidth: 470
    implicitHeight: 264
    Accessible.role: Accessible.Graphic
    Accessible.name: "Vista previa del material Crimson Glass"

    component GlassSurface: Rectangle {
        property real fillAlpha: 0.8
        property bool accentEdge: false
        color: Qt.rgba(root.fill.r, root.fill.g, root.fill.b, fillAlpha)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, root.specularAlpha * 0.35 + 0.03)
        Behavior on color { ColorAnimation { duration: root.motionDuration; easing.type: Theme.easing } }
        Behavior on radius { NumberAnimation { duration: root.motionDuration; easing.type: Theme.easing } }

        Rectangle {
            x: parent.radius * 0.6
            width: parent.width - x * 2
            y: 1
            height: 1
            color: Qt.rgba(1, 1, 1, root.specularAlpha)
        }
        Rectangle {
            visible: parent.accentEdge
            x: parent.radius * 0.6
            width: parent.width - x * 2
            y: 2
            height: 1
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, root.specularAlpha * 0.5)
        }
    }

    component ContactShadow: Rectangle {
        property Item target
        x: target.x + 4 * root.s
        y: target.y + Theme.elevation[3].y * root.s * 0.6
        width: target.width - 8 * root.s
        height: target.height
        radius: target.radius
        color: Qt.rgba(0, 0, 0, root.shadowAlpha * 0.7)
        Behavior on color { ColorAnimation { duration: root.motionDuration } }
    }

    component Line: Rectangle {
        height: Math.max(2, 4 * root.s)
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.42)
    }

    Rectangle {
        id: scene
        anchors.fill: parent
        radius: Theme.radiusPanel
        clip: true
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.tint("#2a1220") }
            GradientStop { position: 1.0; color: "#0b0a0e" }
        }

        // Fondo: colinas del fondo de pantalla DylanOS a escala.
        Rectangle {
            width: 340 * root.s; height: width; radius: width / 2
            x: -90 * root.s; y: 120 * root.s
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.30)
        }
        Rectangle {
            width: 300 * root.s; height: width; radius: width / 2
            x: parent.width - 170 * root.s; y: 60 * root.s
            color: Qt.rgba(0.24, 0.25, 0.53, 0.42)
        }
        Rectangle {
            width: 560 * root.s; height: width; radius: width / 2
            x: -60 * root.s; y: parent.height - 92 * root.s
            color: Qt.rgba(0.08, 0.10, 0.21, 0.92)
        }
        Rectangle {
            width: 420 * root.s; height: width; radius: width / 2
            x: parent.width - 300 * root.s; y: parent.height - 64 * root.s
            color: Qt.rgba(0.05, 0.06, 0.13, 0.95)
        }

        // Barra superior (panel norte, píldora del diseño Órbita).
        GlassSurface {
            id: topBar
            fillAlpha: root.panelAlpha
            width: parent.width * 0.64
            height: 20 * root.s
            radius: height / 2
            x: (parent.width - width) / 2
            y: 10 * root.s
            Row {
                anchors.left: parent.left
                anchors.leftMargin: 12 * root.s
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8 * root.s
                Line { width: 26 * root.s }
                Line { width: 16 * root.s; opacity: 0.7 }
                Line { width: 20 * root.s; opacity: 0.7 }
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 12 * root.s
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6 * root.s
                Repeater {
                    model: 3
                    Rectangle {
                        width: 6 * root.s; height: width; radius: width / 2
                        color: Qt.rgba(1, 1, 1, 0.55)
                    }
                }
            }
        }

        // Ventana de aplicación con decoración Aurorae Crimson Glass.
        ContactShadow { target: appWindow }
        Rectangle {
            id: appWindow
            x: 30 * root.s
            y: 44 * root.s
            width: parent.width * 0.56
            height: parent.height * 0.56
            radius: 10 * root.s
            color: "#161419"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.08)
            clip: true

            GlassSurface {
                id: titleBar
                fillAlpha: root.decorationAlpha
                width: parent.width
                height: 22 * root.s
                radius: 0
                border.width: 0
                color: Qt.rgba(0.165, 0.145, 0.19, fillAlpha)
                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 9 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5 * root.s
                    Repeater {
                        model: ["#FF5F57", "#FEBC2E", "#28C840"]
                        Rectangle {
                            required property var modelData
                            width: 7 * root.s; height: width; radius: width / 2
                            color: modelData
                        }
                    }
                }
                Line {
                    anchors.centerIn: parent
                    width: 54 * root.s
                    color: Qt.rgba(1, 1, 1, 0.62)
                }
            }

            Column {
                x: 8 * root.s
                y: titleBar.height + 10 * root.s
                spacing: 6 * root.s
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        width: 70 * root.s
                        height: 13 * root.s
                        radius: 4 * root.s
                        color: index === 1 ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)
                                           : "transparent"
                        Rectangle {
                            visible: parent.index === 1
                            width: 2; height: parent.height * 0.6
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 1
                            color: Theme.accent
                        }
                        Line {
                            x: 8 * root.s
                            anchors.verticalCenter: parent.verticalCenter
                            width: (parent.index === 1 ? 40 : 34) * root.s
                            color: Qt.rgba(1, 1, 1, parent.index === 1 ? 0.8 : 0.32)
                        }
                    }
                }
            }
            Rectangle {
                x: 88 * root.s
                y: titleBar.height + 10 * root.s
                width: parent.width - x - 10 * root.s
                height: parent.height - y - 10 * root.s
                radius: 6 * root.s
                color: Qt.rgba(1, 1, 1, 0.04)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.06)
                Column {
                    x: 10 * root.s
                    y: 10 * root.s
                    spacing: 7 * root.s
                    Line { width: 60 * root.s; color: Qt.rgba(1, 1, 1, 0.7) }
                    Line { width: 90 * root.s; color: Qt.rgba(1, 1, 1, 0.26) }
                    Line { width: 76 * root.s; color: Qt.rgba(1, 1, 1, 0.26) }
                }
            }
        }

        // Menú emergente de Plasma: el material más denso.
        ContactShadow { target: menu }
        GlassSurface {
            id: menu
            fillAlpha: root.menuAlpha
            accentEdge: true
            x: appWindow.x + appWindow.width - 36 * root.s
            y: 78 * root.s
            width: 128 * root.s
            height: 98 * root.s
            radius: Math.max(4, root.materialRadius * 0.5) * root.s
            Column {
                anchors.fill: parent
                anchors.margins: 7 * root.s
                anchors.topMargin: 9 * root.s
                spacing: 3 * root.s
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        width: parent.width
                        height: 17 * root.s
                        radius: 5 * root.s
                        color: index === 1 ? Theme.accent : "transparent"
                        Line {
                            x: 8 * root.s
                            anchors.verticalCenter: parent.verticalCenter
                            width: [62, 50, 70, 44][parent.index] * root.s
                            color: parent.index === 1 ? Theme.accentText : Qt.rgba(1, 1, 1, 0.5)
                        }
                    }
                }
            }
        }

        // Dock inferior flotante.
        GlassSurface {
            id: dock
            fillAlpha: root.dockAlpha
            width: dockRow.width + 16 * root.s
            height: 34 * root.s
            radius: height * 0.42
            x: (parent.width - width) / 2
            y: parent.height - height - 10 * root.s
            Row {
                id: dockRow
                anchors.centerIn: parent
                spacing: 7 * root.s
                Repeater {
                    model: 6
                    Item {
                        required property int index
                        width: 20 * root.s
                        height: 26 * root.s
                        Rectangle {
                            width: parent.width; height: width
                            radius: 6 * root.s
                            color: Qt.rgba(1, 1, 1, 0.10 + (parent.index % 3) * 0.05)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.10)
                        }
                        Rectangle {
                            visible: parent.index === 1
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            width: 4 * root.s; height: width; radius: width / 2
                            color: Theme.accent
                        }
                    }
                }
            }
        }
    }
}
