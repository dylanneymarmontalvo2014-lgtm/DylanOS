import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root
    property date now: new Date()
    readonly property var spanish: Qt.locale("es_ES")

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Layout.minimumWidth: 192
    Layout.preferredWidth: 218
    Layout.maximumWidth: 252
    Layout.fillHeight: true
    preferredRepresentation: fullRepresentation

    fullRepresentation: Item {
        implicitWidth: clockText.implicitWidth + 24
        implicitHeight: parent ? parent.height : 42

        Text {
            id: clockText
            anchors.centerIn: parent
            text: Qt.formatDate(root.now, root.spanish, "ddd, d 'de' MMM")
                  + "  ·  " + Qt.formatTime(root.now, root.spanish, "HH:mm")
            color: "#FFFFFF"
            font.family: "Inter"
            font.pixelSize: 15
            font.weight: Font.Medium
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
}
