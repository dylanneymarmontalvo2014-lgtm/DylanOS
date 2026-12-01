/*
    Widget «DylanOS»: hora, fecha y uso de CPU y de memoria en dos anillos.
    Usa los sensores de ksystemstats y toma los colores del esquema activo,
    así que se ve bien con el tema oscuro y con el claro.
*/
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation
    toolTipMainText: "DylanOS"
    toolTipSubText: "CPU " + Math.round(cpu.value || 0) + " % · Memoria " + Math.round(memoria.value || 0) + " %"

    property date ahora: new Date()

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
        id: memoriaUsada
        sensorId: "memory/physical/used"
        updateRateLimit: 1500
    }
    Sensors.Sensor {
        id: memoriaTotal
        sensorId: "memory/physical/total"
    }

    component Anillo: ColumnLayout {
        id: anillo

        property real valor: 0
        property color color: Kirigami.Theme.highlightColor
        property string titulo
        property string detalle

        spacing: Kirigami.Units.smallSpacing

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: Kirigami.Units.gridUnit * 3

            Shape {
                id: forma

                readonly property real grosor: Math.max(4, width * 0.09)
                readonly property real radio: width / 2 - grosor

                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height)
                height: width
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.12)
                    strokeWidth: forma.grosor
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: forma.width / 2
                        centerY: forma.height / 2
                        radiusX: forma.radio
                        radiusY: forma.radio
                        startAngle: 0
                        sweepAngle: 360
                    }
                }
                ShapePath {
                    strokeColor: anillo.color
                    strokeWidth: forma.grosor
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: forma.width / 2
                        centerY: forma.height / 2
                        radiusX: forma.radio
                        radiusY: forma.radio
                        startAngle: -90
                        sweepAngle: 360 * Math.min(Math.max(anillo.valor, 0), 100) / 100
                        Behavior on sweepAngle {
                            NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }

            PlasmaComponents.Label {
                anchors.centerIn: forma
                text: Math.round(anillo.valor) + "%"
                font.pixelSize: Math.max(Kirigami.Theme.defaultFont.pixelSize, forma.height * 0.22)
                font.weight: Font.DemiBold
            }
        }

        PlasmaComponents.Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: anillo.titulo
            font.weight: Font.DemiBold
        }
        PlasmaComponents.Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: anillo.detalle
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            elide: Text.ElideRight
        }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 11
        Layout.minimumHeight: Kirigami.Units.gridUnit * 12
        Layout.preferredWidth: Kirigami.Units.gridUnit * 16
        Layout.preferredHeight: Kirigami.Units.gridUnit * 13

        ColumnLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents.Label {
                Layout.fillWidth: true
                text: Qt.formatTime(root.ahora, Qt.locale().timeFormat(Locale.ShortFormat))
                font.pixelSize: Kirigami.Units.gridUnit * 2.6
                font.weight: Font.Light
            }
            PlasmaComponents.Label {
                Layout.fillWidth: true
                text: root.ahora.toLocaleDateString(Qt.locale(), Locale.LongFormat)
                opacity: 0.75
                elide: Text.ElideRight
            }
            Kirigami.Separator {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing
                Layout.bottomMargin: Kirigami.Units.smallSpacing
                opacity: 0.5
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Kirigami.Units.largeSpacing

                Anillo {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    valor: cpu.value || 0
                    color: Kirigami.Theme.linkColor
                    titulo: "CPU"
                    detalle: "Uso total"
                }
                Anillo {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    valor: memoria.value || 0
                    color: Kirigami.Theme.visitedLinkColor
                    titulo: "Memoria"
                    detalle: memoriaUsada.formattedValue + " de " + memoriaTotal.formattedValue
                }
            }
        }
    }
}
