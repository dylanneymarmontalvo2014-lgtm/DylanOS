import QtQuick
import org.dylanos.configuration

// Insignia de estado (Estable, Protegido, Sin cable…): píldora con el tono
// del estado y, opcionalmente, un punto indicador delante del texto.
Rectangle {
    id: root
    property string text: ""
    property color tone: Theme.accentStrong
    property bool dot: false

    width: content.implicitWidth + 16
    height: 22
    radius: height / 2
    color: Qt.rgba(tone.r, tone.g, tone.b, 0.12)
    border.width: 1
    border.color: Qt.rgba(tone.r, tone.g, tone.b, 0.40)
    Accessible.role: Accessible.StaticText
    Accessible.name: text

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 6
        Rectangle {
            visible: root.dot
            anchors.verticalCenter: parent.verticalCenter
            width: 6
            height: 6
            radius: 3
            color: root.tone
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            font.pixelSize: 11
            font.weight: Font.Medium
            font.capitalization: Font.AllUppercase
            font.letterSpacing: 0.6
            color: root.tone
        }
    }
}
