import QtQuick

// Superficie Crimson Glass: tinte de vidrio, filo especular, volumen interior.
// El blur real sigue a cargo del tema Plasma/KWin, sin shaders ni repintado
// de capturas del escritorio. La superficie solo añade color y definición.
Item {
    id: glass
    property bool dark: true
    property bool crimson: true
    property bool nativePanel: true
    property real backgroundOpacity: 0.5
    property real radius: 24
    property color accent: "#DC143C"
    readonly property real strength: Math.max(0, Math.min(1, backgroundOpacity))

    Rectangle {
        id: plate
        anchors.fill: parent
        radius: Math.min(glass.radius, height / 2)
        antialiasing: true
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.alpha(glass.dark ? (glass.crimson ? "#431522" : "#29292C") : "#F9EDF0",
                    glass.strength * (glass.nativePanel ? 0.68 : 0.90))
            }
            GradientStop {
                position: 0.42
                color: Qt.alpha(glass.dark ? (glass.crimson ? "#210B13" : "#151517") : "#F1ECEE",
                    glass.strength * (glass.nativePanel ? 0.78 : 1.0))
            }
            GradientStop {
                position: 1
                color: Qt.alpha(glass.dark ? "#10070C" : "#D7CDD0",
                    glass.strength * (glass.nativePanel ? 0.92 : 1.0))
            }
        }
        border.width: 1
        border.color: glass.dark ? Qt.rgba(1, 1, 1, 0.24 * glass.strength + 0.10)
                                 : Qt.rgba(0.15, 0.04, 0.08, 0.18)

        // Contorno interior, no sombras pesadas: conserva líquido y contraste.
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, plate.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(glass.accent, glass.crimson ? glass.strength * 0.25 : 0)
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 1
            width: Math.max(0, parent.width - plate.radius * 2)
            height: 1
            radius: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.3; color: Qt.rgba(1, 1, 1, glass.strength * 0.7) }
                GradientStop { position: 0.7; color: Qt.alpha(glass.accent, glass.strength * 0.35) }
                GradientStop { position: 1; color: "transparent" }
            }
        }
    }
}
