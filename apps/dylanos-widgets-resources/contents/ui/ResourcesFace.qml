import QtQuick
import "lib"
import "lib/WidgetTokens.js" as Tokens

Item {
    id: face
    property var snapshot: ({})
    readonly property real u: Math.min(width / 356, height / 164)
    implicitWidth: 356
    implicitHeight: 164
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
        anchors.margins: 15 * face.u
        Row {
            id: heading
            spacing: 10 * face.u
            Row {
                height: 18 * face.u
                spacing: 3 * face.u
                Repeater {
                    model: [0.38, 0.66, 1]
                    delegate: Rectangle {
                        required property real modelData
                        anchors.bottom: parent.bottom
                        width: 5 * face.u
                        height: parent.height * modelData
                        radius: 1.5 * face.u
                        color: Tokens.crimsonHover
                    }
                }
            }
            Text {
                text: "Rendimiento"
                color: Tokens.white
                font.family: Tokens.fontFamily
                font.pixelSize: 18 * face.u
                font.weight: Font.DemiBold
            }
        }
        Row {
            anchors.top: heading.bottom
            anchors.topMargin: 8 * face.u
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: 4 * face.u
            Repeater {
                model: [
                    {label:"CPU", ratio:face.snapshot.cpu, value:face.snapshot.cpu == null ? "N/D" : Math.round(face.snapshot.cpu)+"%"},
                    {label:"GPU", ratio:face.snapshot.gpu, value:face.snapshot.gpu == null ? "N/D" : Math.round(face.snapshot.gpu)+"%"},
                    {label:"RAM", ratio:face.snapshot.ramPercent, value:face.snapshot.ramMb == null ? "N/D" : (face.snapshot.ramMb >= 1024 ? (face.snapshot.ramMb/1024).toFixed(1)+" GB" : face.snapshot.ramMb+" MB")}
                ]
                delegate: Item {
                    id: metric
                    required property var modelData
                    width: (parent.width - 8 * face.u) / 3
                    height: parent.height
                    Canvas {
                        id: gauge
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width, parent.height - 17 * face.u)
                        height: width
                        property real ratio: metric.modelData.ratio == null ? -1 : metric.modelData.ratio / 100
                        onRatioChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            const stroke = 7 * face.u;
                            const r = Math.min(width,height)/2 - stroke/2;
                            const start = Math.PI * 0.75;
                            const end = Math.PI * 2.25;
                            ctx.lineWidth = stroke;
                            ctx.lineCap = "round";
                            ctx.strokeStyle = Qt.rgba(1,1,1,0.14);
                            ctx.beginPath();
                            ctx.arc(width/2,height/2,r,start,end);
                            ctx.stroke();
                            if (ratio >= 0 && ratio > 0) {
                                ctx.strokeStyle = Tokens.crimsonHover;
                                ctx.beginPath();
                                ctx.arc(width/2,height/2,r,start,start+(end-start)*Math.min(1,ratio));
                                ctx.stroke();
                            }
                        }
                    }
                    Text {
                        anchors.centerIn: gauge
                        text: metric.modelData.value
                        color: Tokens.white
                        font.family: Tokens.fontFamily
                        font.weight: Font.DemiBold
                        font.pixelSize: (metric.modelData.label === "RAM" ? 16 : 20) * face.u
                    }
                    Text {
                        anchors.top: gauge.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: metric.modelData.label
                        color: Tokens.materialTextSecondary.crimson
                        font.family: Tokens.fontFamily
                        font.pixelSize: 14 * face.u
                    }
                }
            }
        }
    }
}
