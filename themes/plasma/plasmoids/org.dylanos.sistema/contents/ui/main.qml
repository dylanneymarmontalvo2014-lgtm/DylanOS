/*
    Widget «DylanOS Órbita»: la hora dentro de un anillo (el anillo grande es
    lo que va del día y el delgado, los segundos) y tres medidores redondos de
    CPU, memoria y disco. Usa los sensores de ksystemstats y los colores del
    esquema activo, así que se ve bien con el tema oscuro y con el claro.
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

    property date ahora: new Date()
    readonly property real dia: (ahora.getHours() * 60 + ahora.getMinutes()) / 1440
    readonly property real segundos: ahora.getSeconds() / 60
    // La fecha larga del idioma del sistema, sin el año («martes, 1 de diciembre»).
    readonly property string formatoFecha: Qt.locale().dateFormat(Locale.LongFormat)
                                           .replace(/(\s*'de')?[\s,.]*y+[.]?/, "").trim()

    readonly property color fondo: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g,
                                           Kirigami.Theme.backgroundColor.b, 0.84)
    readonly property color borde: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                           Kirigami.Theme.textColor.b, 0.10)
    readonly property color pista: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                           Kirigami.Theme.textColor.b, 0.10)

    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    Kirigami.Theme.inherit: false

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

    // Un arco sobre su pista, de 0 a 1, que empieza arriba.
    component Arco: Shape {
        id: arco

        property real valor: 0
        property real grosor: 8
        property color color: Kirigami.Theme.highlightColor
        property color colorPista: root.pista
        readonly property real radio: width / 2 - grosor / 2

        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: arco.colorPista
            strokeWidth: arco.grosor
            fillColor: "transparent"
            PathAngleArc {
                centerX: arco.width / 2
                centerY: arco.height / 2
                radiusX: arco.radio
                radiusY: arco.radio
                startAngle: 0
                sweepAngle: 360
            }
        }
        ShapePath {
            strokeColor: arco.color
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
                Behavior on sweepAngle {
                    NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                }
            }
        }
    }

    component Medidor: Rectangle {
        id: medidor

        property real valor: 0
        property string titulo
        property color colorArco

        radius: width / 2
        color: root.fondo
        border.color: root.borde
        border.width: 1

        Arco {
            anchors.fill: parent
            anchors.margins: parent.width * 0.1
            grosor: Math.max(4, parent.width * 0.07)
            valor: medidor.valor / 100
            color: medidor.colorArco
        }
        ColumnLayout {
            anchors.centerIn: parent
            spacing: 0
            PlasmaComponents.Label {
                Layout.alignment: Qt.AlignHCenter
                text: Math.round(medidor.valor) + "%"
                font.pixelSize: Math.max(Kirigami.Theme.defaultFont.pixelSize, medidor.width * 0.19)
                font.weight: Font.DemiBold
            }
            PlasmaComponents.Label {
                Layout.alignment: Qt.AlignHCenter
                text: medidor.titulo
                opacity: 0.7
                font: Kirigami.Theme.smallFont
            }
        }
    }

    fullRepresentation: Item {
        id: lienzo

        readonly property real separacion: Kirigami.Units.gridUnit
        readonly property real ladoMedidor: Math.min((width - 2 * separacion) / 3, height * 0.22)
        readonly property real ladoReloj: Math.min(width, height - ladoMedidor - separacion)

        Layout.minimumWidth: Kirigami.Units.gridUnit * 12
        Layout.minimumHeight: Kirigami.Units.gridUnit * 16
        Layout.preferredWidth: Kirigami.Units.gridUnit * 19
        Layout.preferredHeight: Kirigami.Units.gridUnit * 26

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

            Arco {
                id: anilloDia
                anchors.fill: parent
                anchors.margins: parent.width * 0.04
                grosor: Math.max(6, parent.width * 0.03)
                valor: root.dia
                color: Kirigami.Theme.linkColor
            }
            Arco {
                anchors.fill: anilloDia
                anchors.margins: anilloDia.grosor * 2.2
                grosor: Math.max(2, anilloDia.grosor * 0.4)
                valor: root.segundos
                color: Kirigami.Theme.visitedLinkColor
                colorPista: Qt.rgba(root.pista.r, root.pista.g, root.pista.b, 0.06)
            }

            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width * 0.7
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.formatTime(root.ahora, Qt.locale().timeFormat(Locale.ShortFormat))
                    font.pixelSize: reloj.width * 0.2
                    font.weight: Font.Light
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: Kirigami.Theme.defaultFont.pixelSize
                }
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: root.ahora.toLocaleDateString(Qt.locale(), root.formatoFecha)
                    opacity: 0.75
                    elide: Text.ElideRight
                }
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: Kirigami.Units.smallSpacing
                    implicitWidth: chip.implicitWidth + Kirigami.Units.gridUnit
                    implicitHeight: chip.implicitHeight + Kirigami.Units.smallSpacing * 2
                    radius: height / 2
                    color: Qt.rgba(Kirigami.Theme.linkColor.r, Kirigami.Theme.linkColor.g, Kirigami.Theme.linkColor.b, 0.14)

                    PlasmaComponents.Label {
                        id: chip
                        anchors.centerIn: parent
                        text: Math.round(root.dia * 100) + " % del día"
                        color: Kirigami.Theme.linkColor
                        font.weight: Font.Medium
                    }
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: reloj.bottom
            anchors.topMargin: lienzo.separacion
            spacing: lienzo.separacion

            Medidor {
                width: lienzo.ladoMedidor
                height: width
                valor: cpu.value || 0
                titulo: "CPU"
                colorArco: Kirigami.Theme.linkColor
            }
            Medidor {
                width: lienzo.ladoMedidor
                height: width
                valor: memoria.value || 0
                titulo: "Memoria"
                colorArco: Kirigami.Theme.visitedLinkColor
            }
            Medidor {
                width: lienzo.ladoMedidor
                height: width
                valor: disco.value || 0
                titulo: "Disco"
                colorArco: Kirigami.Theme.positiveTextColor
            }
        }
    }
}
