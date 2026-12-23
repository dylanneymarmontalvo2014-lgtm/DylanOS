import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    P5Support.DataSource {
        id: launcher
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => disconnectSource(sourceName)
    }

    function abrir(comando) {
        launcher.connectSource(comando)
    }

    fullRepresentation: Item {
        implicitWidth: 112
        implicitHeight: 420

        Column {
            id: accesos
            anchors.fill: parent
            spacing: 12
            opacity: 0
            transform: Translate { id: desplazamiento; x: -96 }

            Repeater {
                model: [
                    { nombre: "Carpeta\npersonal", icono: "folder-home", comando: "dylanos-explorer" },
                    { nombre: "Papelera", icono: "user-trash", comando: "dylanos-explorer --path trash:/" },
                    { nombre: "Tienda\nDylanOS", icono: "dylanos-store", comando: "gtk-launch org.dylanos.store.desktop" },
                    { nombre: "Configuración", icono: "dylanos-configuration", comando: "dylanos-configuration" }
                ]
                delegate: Item {
                    required property var modelData
                    width: accesos.width
                    height: 96

                    Kirigami.Icon {
                        source: modelData.icono
                        width: 62
                        height: 62
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                    }
                    Text {
                        text: modelData.nombre
                        color: "white"
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        horizontalAlignment: Text.AlignHCenter
                        anchors.top: parent.top
                        anchors.topMargin: 65
                        anchors.horizontalCenter: parent.horizontalCenter
                        style: Text.Outline
                        styleColor: "#80000000"
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        onDoubleClicked: root.abrir(modelData.comando)
                    }
                }
            }

            ParallelAnimation {
                id: entrada
                NumberAnimation { target: accesos; property: "opacity"; from: 0; to: 1; duration: 240 }
                NumberAnimation { target: desplazamiento; property: "x"; from: -96; to: 0; duration: 240; easing.type: Easing.OutCubic }
            }
            Component.onCompleted: {
                if (Kirigami.Units.longDuration === 0) {
                    accesos.opacity = 1
                    desplazamiento.x = 0
                } else {
                    entrada.start()
                }
            }
        }
    }
}
