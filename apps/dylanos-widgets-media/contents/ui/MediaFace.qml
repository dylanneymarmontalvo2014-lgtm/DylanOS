import QtQuick
import "lib"
import "lib/WidgetTokens.js" as Tokens

Item {
    id: face
    property var snapshot: ({})
    property url logo: "file:///usr/share/dylanos/branding/logo.png"
    signal control(string action)
    readonly property real u: Math.min(width / 356, height / 132)
    implicitWidth: 356
    implicitHeight: 132
    // Capa de contraste debajo del vidrio existente, sin duplicar la animación.
    Rectangle {
        anchors.fill: parent
        radius: Tokens.radiusWidget
        color: Qt.rgba(0, 0, 0, 0.28)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.25)
    }
    WidgetCard { anchors.fill: parent; variant: Tokens.variantCrimson; showShadow: false }
    Item {
        anchors.fill: parent
        anchors.margins: 14 * face.u
        Rectangle {
            id: cover
            width: Math.min(parent.height, 104 * face.u)
            height: width
            anchors.verticalCenter: parent.verticalCenter
            radius: 12 * face.u
            gradient: Gradient {
                GradientStop { position: 0; color: Tokens.materialFillTop.crimson }
                GradientStop { position: 1; color: Tokens.black }
            }
            border.width: 1
            border.color: Tokens.crimsonHover
            Image {
                anchors.fill: parent
                anchors.margins: face.snapshot.art ? 3 * face.u : 20 * face.u
                source: face.snapshot.art || face.logo
                fillMode: Image.PreserveAspectFit
                smooth: true
            }
        }
        Column {
            anchors.left: cover.right
            anchors.leftMargin: 16 * face.u
            anchors.right: parent.right
            anchors.verticalCenter: cover.verticalCenter
            spacing: 9 * face.u
            Text {
                width: parent.width
                text: face.snapshot.available ? (face.snapshot.title || "Sin metadatos") : "Sin reproducción"
                color: Tokens.white
                font.family: Tokens.fontFamily
                font.pixelSize: 19 * face.u
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: face.snapshot.available ? (face.snapshot.artist || "Reproductor conectado") : "Disfruta tu música"
                color: Tokens.materialTextSecondary.crimson
                font.family: Tokens.fontFamily
                font.pixelSize: 14 * face.u
                elide: Text.ElideRight
            }
            Row {
                width: parent.width
                spacing: 10 * face.u
                Repeater {
                    model: [{glyph:"⏮", action:"previous"}, {glyph:face.snapshot.playing ? "Ⅱ" : "▶", action:"play-pause"}, {glyph:"⏭", action:"next"}]
                    delegate: Rectangle {
                        id: button
                        required property var modelData
                        width: (parent.width - 20 * face.u)/3
                        height: 30 * face.u
                        radius: 8 * face.u
                        color: area.containsMouse && area.enabled ? Qt.rgba(1,1,1,0.09) : "transparent"
                        opacity: face.snapshot.available ? 1 : 0.56
                        Text {
                            anchors.centerIn: parent
                            text: button.modelData.glyph
                            color: Tokens.white
                            font.family: Tokens.fontFamily
                            font.pixelSize: 24 * face.u
                        }
                        MouseArea {
                            id: area
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !!face.snapshot.available
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: face.control(button.modelData.action)
                        }
                    }
                }
            }
        }
    }
}
