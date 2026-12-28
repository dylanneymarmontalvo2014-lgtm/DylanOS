import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import QtQuick.Controls as QQC2
import org.kde.notificationmanager as NotificationManager

/*
 * DylanOS Control Center — replicado del preview controlcenter_preview.png.
 *
 * En la barra superior muestra el icono de campana con el número de
 * notificaciones (compact representation); al pulsarlo se despliega el panel
 * completo: Notificaciones (modelo real de Plasma) + Centro de Control
 * (toggles, brillo, volumen y reproductor conectados al sistema real).
 */
PlasmoidItem {
    id: root

    readonly property int notificationCount: notifModel.count

    NotificationManager.Notifications {
        id: notifModel
        showExpired: false
        showJobs: false
        limit: 50
    }

    preferredRepresentation: compactRepresentation

    // Do not poll audio/network/appearance while the popover is closed.
    onExpandedChanged: SystemStatus.setMonitoringActive(root.expanded)
    Component.onCompleted: SystemStatus.setMonitoringActive(root.expanded)

    compactRepresentation: Item {
        // Mismo paso que los iconos de la bandeja (referencia: 30 px).
        Layout.minimumWidth: 27
        Layout.minimumHeight: 22

        // El centro de control tiene su icono propio junto a las notificaciones.
        Rectangle {
            id: avatarCircle
            width: 22; height: 22; radius: 11
            color: mouseArea.containsMouse || root.expanded ? "#4433222A" : "transparent"
            anchors.centerIn: parent

            // Deslizadores dibujados: no dependen del tema de iconos instalado.
            Item {
                anchors.centerIn: parent
                width: 16; height: 14

                Repeater {
                    model: [{ y: 3, knob: 10 }, { y: 10, knob: 3 }]
                    delegate: Item {
                        required property var modelData
                        width: parent.width
                        height: 6
                        y: modelData.y - 3

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 1.6
                            radius: 0.8
                            color: "#FFFFFF"
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            x: modelData.knob - width / 2
                            width: 6; height: 6; radius: 3
                            color: "#0A0A0A"
                            border.width: 1.6
                            border.color: "#FFFFFF"
                        }
                    }
                }
            }
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Button
            Accessible.name: root.notificationCount > 0 ? "Centro de control, " + root.notificationCount + " notificaciones" : "Abrir centro de control"
            onClicked: root.expanded = !root.expanded
        }
    }

    fullRepresentation: Item {
        Layout.preferredWidth: 980
        Layout.preferredHeight: 780
        Layout.minimumWidth: 760
        Layout.minimumHeight: 600

        RowLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 16

            NotificationsPanel {
                notificationModel: notifModel
                Layout.fillHeight: true
                Layout.preferredWidth: parent.width * 0.52
            }

            ControlCenterPanel {
                active: root.expanded
                Layout.fillHeight: true
                Layout.fillWidth: true
            }
        }
    }
}
