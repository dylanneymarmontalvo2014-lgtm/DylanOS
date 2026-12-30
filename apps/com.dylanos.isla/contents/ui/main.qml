/*
    Isla de DylanOS Órbita: la cápsula negra del centro de arriba.
    Sin música muestra la hora y la fecha; cuando algo suena se estira y
    enseña la portada, la canción, unas barras que se mueven y la hora.
    Un clic sobre la canción la pausa o la sigue. Siempre es oscura, como
    una isla dinámica, también con el tema claro.
*/
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.private.mpris as Mpris
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // Paleta oficial de DylanOS (branding/colors/dylanos.conf).
    readonly property color fondo: "#0A0A0A"
    readonly property color texto: "#FFFFFF"
    readonly property color suave: "#B3B3B3"
    readonly property color carmesi: "#DC143C"
    readonly property color rosa: "#FF2A54"

    property date ahora: new Date()

    readonly property var reproductor: mpris.currentPlayer
    readonly property int estado: reproductor ? reproductor.playbackStatus : 0
    readonly property bool sonando: estado === Mpris.PlaybackStatus.Playing
    readonly property bool hayMusica: estado > Mpris.PlaybackStatus.Stopped && cancion.length > 0
    readonly property string cancion: reproductor ? reproductor.track : ""
    readonly property string artista: reproductor ? reproductor.artist : ""
    readonly property string portada: reproductor ? reproductor.artUrl : ""
    readonly property string app: reproductor ? reproductor.identity : ""

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    toolTipMainText: hayMusica ? cancion : Qt.formatDate(ahora, Qt.locale().dateFormat(Locale.LongFormat))
    toolTipSubText: hayMusica ? (artista ? artista + " · " + app : app) : ""

    Mpris.Mpris2Model {
        id: mpris
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.ahora = new Date()
    }

    fullRepresentation: Item {
        id: isla

        readonly property real alto: Math.max(height, Kirigami.Units.gridUnit * 2)

        Layout.minimumWidth: fila.implicitWidth + Kirigami.Units.largeSpacing * 2
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Layout.fillHeight: true

        Behavior on Layout.minimumWidth {
            NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
        }

        // La cápsula tapa el fondo del panel (que es del color del tema) para
        // quedar siempre oscura: cubre el relleno que Plasma deja alrededor
        // del widget (6 px arriba y abajo, 8 px a la izquierda y 12 a la derecha,
        // donde Plasma suma el hueco entre applets).
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: -6
            anchors.bottomMargin: -6
            anchors.leftMargin: -8
            anchors.rightMargin: -12
            radius: height / 2
            color: root.fondo
            border.color: Qt.rgba(1, 1, 1, 0.10)
            border.width: 1
        }

        RowLayout {
            id: fila
            anchors.centerIn: parent
            height: parent.height
            spacing: Kirigami.Units.largeSpacing

            // Portada redonda (o un círculo con degradado si el reproductor no da una).
            Item {
                visible: root.hayMusica
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: root.rosa }
                        GradientStop { position: 1; color: "#7A0A20" }
                    }
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: parent.width * 0.5
                        height: width
                        source: "media-default-album"
                        color: "white"
                        isMask: true
                    }
                }
                Kirigami.ShadowedImage {
                    anchors.fill: parent
                    visible: root.portada.length > 0 && status === Image.Ready
                    source: root.portada
                    radius: width / 2
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: width * 2
                    sourceSize.height: height * 2
                }
            }

            ColumnLayout {
                visible: root.hayMusica
                spacing: 0
                Layout.maximumWidth: Kirigami.Units.gridUnit * 10

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: root.cancion
                    color: root.texto
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: root.sonando ? (root.artista || root.app) : "En pausa"
                    color: root.suave
                    font: Kirigami.Theme.smallFont
                    elide: Text.ElideRight
                }
            }

            // Barras que suben y bajan mientras suena.
            Row {
                visible: root.hayMusica
                spacing: 3
                Layout.alignment: Qt.AlignVCenter
                Repeater {
                    model: [0.45, 0.9, 0.6, 1.0]
                    Rectangle {
                        required property real modelData
                        required property int index
                        width: 3
                        radius: 1.5
                        color: root.rosa
                        anchors.bottom: parent.bottom
                        property real base: modelData
                        height: Kirigami.Units.gridUnit * base
                        SequentialAnimation on height {
                            running: root.sonando
                            loops: Animation.Infinite
                            NumberAnimation { to: Kirigami.Units.gridUnit * 0.3; duration: 260 + index * 70; easing.type: Easing.InOutSine }
                            NumberAnimation { to: Kirigami.Units.gridUnit * base; duration: 260 + index * 70; easing.type: Easing.InOutSine }
                        }
                    }
                }
                height: Kirigami.Units.gridUnit
            }

            Rectangle {
                visible: root.hayMusica
                Layout.preferredWidth: 1
                Layout.preferredHeight: parent.height * 0.6
                color: Qt.rgba(1, 1, 1, 0.14)
            }

            PlasmaComponents.Label {
                text: Qt.formatTime(root.ahora, Qt.locale().timeFormat(Locale.ShortFormat))
                color: root.texto
                font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.15)
                font.weight: Font.DemiBold
            }

            Rectangle {
                visible: !root.hayMusica
                Layout.preferredWidth: 4
                Layout.preferredHeight: 4
                radius: 2
                color: root.rosa
            }

            PlasmaComponents.Label {
                visible: !root.hayMusica
                text: Qt.formatDate(root.ahora, "ddd d MMM")
                color: root.suave
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.hayMusica && root.reproductor
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.sonando ? root.reproductor.Pause() : root.reproductor.Play()
        }
    }
}
