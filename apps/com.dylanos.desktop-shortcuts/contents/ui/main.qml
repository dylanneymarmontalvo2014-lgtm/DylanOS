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

    // En la sesión live, dylanos-widget-layout escribe modoLive=true: el
    // escritorio de vista previa no lleva accesos normales, solo el
    // instalador, en el mismo lugar donde vive la papelera.
    readonly property var elementos: Plasmoid.configuration.modoLive
        ? [
            { nombre: "Instalar\nDylanOS", icono: "distributor-logo-dylanos", comando: "dylanos-installer" }
          ]
        : [
            { nombre: "Carpeta\npersonal", icono: "folder-home", comando: "dylanos-explorer" },
            { nombre: "Papelera", icono: "user-trash", comando: "dylanos-explorer --path trash:/" },
            { nombre: "Tienda\nDylanOS", icono: "dylanos-store", comando: "gtk-launch org.dylanos.store.desktop" },
            { nombre: "Configuración", icono: "dylanos-configuration", comando: "dylanos-configuration" }
          ]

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
        id: caja
        // Geometría exacta de la referencia (ver contents/config/main.xml).
        readonly property var diseno: String(Plasmoid.configuration.designRect || "").split(",").map(Number)
        readonly property bool fija: diseno.length === 6 && diseno[2] > 0 && diseno[3] > 0
            && Math.abs(width - diseno[4]) <= 1 && Math.abs(height - diseno[5]) <= 1
        implicitWidth: 128
        implicitHeight: 472

        Item {
            id: face
            x: caja.fija ? caja.diseno[0] : 0
            y: caja.fija ? caja.diseno[1] : 0
            width: caja.fija ? caja.diseno[2] : caja.width
            height: caja.fija ? caja.diseno[3] : caja.height
            readonly property real u: Math.min(width / caja.implicitWidth, height / caja.implicitHeight)

            Column {
                id: accesos
                anchors.fill: parent
                spacing: 8 * face.u
                opacity: 0
                transform: Translate { id: desplazamiento; x: -96 }

                Repeater {
                    model: root.elementos
                    delegate: Item {
                        required property var modelData
                        width: accesos.width
                        height: 112 * face.u

                        Kirigami.Icon {
                            source: modelData.icono
                            width: 72 * face.u
                            height: width
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                        }
                        Text {
                            text: modelData.nombre
                            color: "white"
                            font.pixelSize: 15 * face.u
                            // Peso e interlineado de la referencia (dos líneas a 21 px).
                            font.weight: Font.Normal
                            lineHeightMode: Text.FixedHeight
                            lineHeight: 21 * face.u
                            horizontalAlignment: Text.AlignHCenter
                            anchors.top: parent.top
                            anchors.topMargin: 76 * face.u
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
}
