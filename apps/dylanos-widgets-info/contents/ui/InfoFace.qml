import QtQuick
import "lib"
import "lib/WidgetTokens.js" as Tokens

Item {
    id: face
    property var snapshot: ({})
    property url logo: "file:///usr/share/dylanos/branding/logo.png"
    readonly property real u: Math.min(width / 356, height / 226)
    implicitWidth: 356
    implicitHeight: 226

    // Capa de contraste debajo del vidrio existente, sin duplicar la animación.
    Rectangle {
        anchors.fill: parent
        radius: Tokens.radiusWidget
        color: Qt.rgba(0, 0, 0, 0.28)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.25)
    }
    WidgetCard {
        anchors.fill: parent
        variant: Tokens.variantCrimson
        showShadow: false
    }
    Item {
        anchors.fill: parent
        anchors.margins: 16 * face.u

        Image {
            id: mark
            width: 53 * face.u
            height: width
            source: face.logo
            fillMode: Image.PreserveAspectFit
            smooth: true
        }
        Column {
            id: identity
            anchors.left: mark.right
            anchors.leftMargin: 13 * face.u
            anchors.right: parent.right
            anchors.verticalCenter: mark.verticalCenter
            spacing: 2 * face.u
            Text {
                width: parent.width
                text: "DylanOS"
                color: Tokens.white
                font.family: Tokens.fontFamily
                font.pixelSize: 26 * face.u
                font.bold: true
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: face.snapshot.installed ? "Crimson " + (face.snapshot.version || "—") : "Vista previa · " + (face.snapshot.hostLabel || face.snapshot.distribution || "—")
                color: Tokens.materialTextSecondary.crimson
                font.family: Tokens.fontFamily
                font.pixelSize: 13.5 * face.u
                elide: Text.ElideRight
            }
        }
        Rectangle {
            id: divider
            anchors.top: mark.bottom
            anchors.topMargin: 11 * face.u
            width: parent.width
            height: 1
            color: Qt.rgba(1,1,1,0.17)
        }
        Column {
            anchors.top: divider.bottom
            anchors.topMargin: 11 * face.u
            width: parent.width
            spacing: 10 * face.u
            Repeater {
                model: [
                    ["◈", "Base: " + (face.snapshot.base || "—")],
                    ["⚙", "Kernel: " + (face.snapshot.kernel || "—")],
                    ["▣", "Entorno: " + (face.snapshot.desktop || "—")],
                    ["◷", "Tiempo activo: " + (face.snapshot.uptime || "—")]
                ]
                delegate: Row {
                    required property var modelData
                    width: parent.width
                    spacing: 10 * face.u
                    Text {
                        width: 22 * face.u
                        text: modelData[0]
                        color: Tokens.crimsonHover
                        font.family: Tokens.fontFamily
                        font.pixelSize: 19 * face.u
                        horizontalAlignment: Text.AlignHCenter
                    }
                    Text {
                        width: parent.width - 32 * face.u
                        text: modelData[1]
                        color: Tokens.white
                        font.family: Tokens.fontFamily
                        font.pixelSize: 15 * face.u
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
