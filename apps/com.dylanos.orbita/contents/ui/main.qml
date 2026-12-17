/*
    Widget «DylanOS Órbita»: el reloj grande del diseño Órbita, en Crimson.
    - Un círculo con la hora, la fecha y una píldora con cuánto va del día.
    - El anillo grueso (degradado carmesí) marca lo que va del día y el
      delgado, los segundos.
    - Debajo, tres burbujas con el uso de CPU, memoria y disco.
    Usa los sensores de ksystemstats. Con el tema claro cambia a la paleta clara.
*/
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors

PlasmoidItem {
    id: root

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation
    toolTipMainText: "DylanOS"
    toolTipSubText: "CPU " + Math.round(cpu.value || 0) + " % · Memoria " + Math.round(memoria.value || 0)
                    + " % · Disco " + Math.round(disco.value || 0) + " %"

    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    Kirigami.Theme.inherit: false

    property date ahora: new Date()
    readonly property real dia: (ahora.getHours() * 60 + ahora.getMinutes()) / 1440
    readonly property real segundos: ahora.getSeconds() / 60
    // La fecha larga del idioma del sistema, sin el año («martes, 1 de diciembre»).
    readonly property string formatoFecha: Qt.locale().dateFormat(Locale.LongFormat)
                                           .replace(/(\s*'de')?[\s,.]*y+[.]?/, "").trim()

    // Paleta oficial de DylanOS (branding/colors/dylanos.conf) y su versión clara.
    readonly property bool oscuro: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark
    readonly property color fondo: oscuro ? Qt.rgba(10 / 255, 10 / 255, 10 / 255, 0.84) : Qt.rgba(1, 1, 1, 0.86)
    readonly property color borde: oscuro ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
    readonly property color pista: oscuro ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color texto: oscuro ? "#FFFFFF" : "#141414"
    readonly property color suave: oscuro ? "#B3B3B3" : "#5A5A5A"
    readonly property color carmesi: oscuro ? "#DC143C" : "#C8102E"
    readonly property color rosa: oscuro ? "#FF5470" : "#E0405C"
    readonly property color oscuroCarmesi: oscuro ? "#8B0A24" : "#9E0C26"
    readonly property color gris: oscuro ? "#B3B3B3" : "#6B6B6B"

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.ahora = new Date()
    }

    Sensors.Sensor {
        id: cpu
        sensorId: "cpu/all/usage"
        updateRateLimit: 1500
    }
    Sensors.Sensor {
        id: memoria
        sensorId: "memory/physical/usedPercent"
        updateRateLimit: 1500
    }
    Sensors.Sensor {
        id: disco
        sensorId: "disk/all/usedPercent"
        updateRateLimit: 5000
    }

    // Pista completa de un anillo.
    component Pista: Shape {
        id: pistaForma
        property real radio
        property real grosor
        property color color
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: pistaForma.color
            strokeWidth: pistaForma.grosor
            fillColor: "transparent"
            PathAngleArc {
                centerX: pistaForma.width / 2
                centerY: pistaForma.height / 2
                radiusX: pistaForma.radio
                radiusY: pistaForma.radio
                startAngle: 0
                sweepAngle: 360
            }
        }
    }

    // Arco de un solo color con puntas redondas, de 0 a 1 desde arriba.
    component Arco: Shape {
        id: arco
        property real radio
        property real grosor
        property real valor
        property color color
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: arco.valor > 0 ? arco.color : "transparent"
            strokeWidth: arco.grosor
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: arco.width / 2
                centerY: arco.height / 2
                radiusX: arco.radio
                radiusY: arco.radio
                startAngle: -90
                sweepAngle: 360 * Math.min(Math.max(arco.valor, 0), 1)
                // Sin Behavior: cada cambio de valor repintaba la escena
                // completa a la frecuencia del compositor. Medido en la ISO
                // del 2026-12-11 (QEMU, llvmpipe, 75 Hz): plasmashell pasaba
                // de ~105 % de un núcleo a ~7 % al quitarlo. Los arcos de los
                // medidores se actualizan cada 1,5 s y el de segundos cada 1 s;
                // el salto es imperceptible y no encola animaciones continuas.
            }
        }
    }

    // Arco con degradado: se dibuja como una banda rellena (Qt no pinta
    // degradados en los trazos) con dos círculos de punta.
    component ArcoDegradado: Shape {
        id: banda
        property real radio
        property real grosor
        property real valor
        property color desde
        property color hasta
        readonly property real barrido: 360 * Math.min(Math.max(valor, 0.002), 0.999)
        readonly property real fin: (-90 + barrido) * Math.PI / 180
        readonly property real cx: width / 2
        readonly property real cy: height / 2

        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillRule: ShapePath.WindingFill
            fillGradient: LinearGradient {
                x1: 0; y1: 0
                x2: banda.width; y2: banda.height
                GradientStop { position: 0; color: banda.desde }
                GradientStop { position: 1; color: banda.hasta }
            }
            PathAngleArc {
                moveToStart: true
                centerX: banda.cx; centerY: banda.cy
                radiusX: banda.radio + banda.grosor / 2; radiusY: radiusX
                startAngle: -90; sweepAngle: banda.barrido
            }
            PathAngleArc {
                moveToStart: false
                centerX: banda.cx; centerY: banda.cy
                radiusX: banda.radio - banda.grosor / 2; radiusY: radiusX
                startAngle: -90 + banda.barrido; sweepAngle: -banda.barrido
            }
            PathAngleArc {
                moveToStart: true
                centerX: banda.cx; centerY: banda.cy - banda.radio
                radiusX: banda.grosor / 2; radiusY: radiusX
                startAngle: 0; sweepAngle: 360
            }
            PathAngleArc {
                moveToStart: true
                centerX: banda.cx + banda.radio * Math.cos(banda.fin)
                centerY: banda.cy + banda.radio * Math.sin(banda.fin)
                radiusX: banda.grosor / 2; radiusY: radiusX
                startAngle: 0; sweepAngle: 360
            }
        }
    }

    component Medidor: Rectangle {
        id: medidor

        property real valor: 0
        property string titulo
        property color colorArco
        readonly property real grosor: width * 0.07

        radius: width / 2
        color: root.fondo
        border.color: root.borde
        border.width: 1

        Pista {
            anchors.fill: parent
            radio: medidor.width * 0.4
            grosor: medidor.grosor
            color: root.pista
        }
        Arco {
            anchors.fill: parent
            radio: medidor.width * 0.4
            grosor: medidor.grosor
            valor: Math.round(Math.min(Math.max(medidor.valor, 0), 100)) / 100
            color: medidor.colorArco
        }
        ColumnLayout {
            anchors.centerIn: parent
            spacing: 0
            PlasmaComponents.Label {
                Layout.alignment: Qt.AlignHCenter
                text: Math.round(medidor.valor) + "%"
                color: root.texto
                font.pixelSize: Math.round(medidor.width * 0.19)
                font.weight: Font.DemiBold
            }
            PlasmaComponents.Label {
                Layout.alignment: Qt.AlignHCenter
                text: medidor.titulo
                color: root.suave
                font.pixelSize: Math.max(9, Math.round(medidor.width * 0.11))
            }
        }
    }

    fullRepresentation: Item {
        id: lienzo

        // Medidas del boceto: reloj de 340 y burbujas de 100 con 20 de separación.
        readonly property real escala: Math.min(width / 340, height / 480)
        readonly property real ladoReloj: 340 * escala
        readonly property real ladoMedidor: 100 * escala
        readonly property real separacion: 20 * escala

        Layout.minimumWidth: Kirigami.Units.gridUnit * 12
        Layout.minimumHeight: Kirigami.Units.gridUnit * 16
        Layout.preferredWidth: Kirigami.Units.gridUnit * 19
        Layout.preferredHeight: Kirigami.Units.gridUnit * 27

        Rectangle {
            id: reloj

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            width: lienzo.ladoReloj
            height: width
            radius: width / 2
            color: root.fondo
            border.color: root.borde
            border.width: 1

            readonly property real e: width / 340

            Pista {
                anchors.fill: parent
                radio: 150 * reloj.e
                grosor: 10 * reloj.e
                color: Qt.rgba(root.pista.r, root.pista.g, root.pista.b, 0.08)
            }
            ArcoDegradado {
                anchors.fill: parent
                radio: 150 * reloj.e
                grosor: 10 * reloj.e
                valor: root.dia
                desde: root.rosa
                hasta: root.oscuroCarmesi
            }
            Pista {
                anchors.fill: parent
                radio: 126 * reloj.e
                grosor: 4 * reloj.e
                color: Qt.rgba(root.pista.r, root.pista.g, root.pista.b, 0.06)
            }
            Arco {
                anchors.fill: parent
                radio: 126 * reloj.e
                grosor: 4 * reloj.e
                valor: root.segundos
                color: root.rosa
            }

            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width * 0.72
                spacing: 6 * reloj.e

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.formatTime(root.ahora, Qt.locale().timeFormat(Locale.ShortFormat))
                    color: root.texto
                    font.pixelSize: 72 * reloj.e
                    font.weight: Font.Light
                    font.letterSpacing: -2 * reloj.e
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: Kirigami.Theme.defaultFont.pixelSize
                }
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: root.ahora.toLocaleDateString(Qt.locale(), root.formatoFecha)
                    color: root.suave
                    font.pixelSize: Math.max(10, 15 * reloj.e)
                    elide: Text.ElideRight
                }
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 10 * reloj.e
                    implicitWidth: chip.implicitWidth + 28 * reloj.e
                    implicitHeight: 30 * reloj.e
                    radius: height / 2
                    color: Qt.rgba(root.carmesi.r, root.carmesi.g, root.carmesi.b, 0.16)

                    PlasmaComponents.Label {
                        id: chip
                        anchors.centerIn: parent
                        text: Math.round(root.dia * 100) + " % del día"
                        color: root.rosa
                        font.pixelSize: Math.max(10, 13 * reloj.e)
                        font.weight: Font.Medium
                    }
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: reloj.bottom
            anchors.topMargin: lienzo.separacion * 2
            spacing: lienzo.separacion

            Medidor {
                width: lienzo.ladoMedidor
                height: width
                valor: cpu.value || 0
                titulo: "CPU"
                colorArco: root.carmesi
            }
            Medidor {
                width: lienzo.ladoMedidor
                height: width
                valor: memoria.value || 0
                titulo: "Memoria"
                colorArco: root.rosa
            }
            Medidor {
                width: lienzo.ladoMedidor
                height: width
                valor: disco.value || 0
                titulo: "Disco"
                colorArco: root.gris
            }
        }
    }
}
