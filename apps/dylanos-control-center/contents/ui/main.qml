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
        Layout.minimumWidth: 38
        Layout.minimumHeight: 26

        // El centro de control tiene su icono propio junto a las notificaciones.
        Rectangle {
            id: avatarCircle
            width: 22; height: 22; radius: 11
            color: mouseArea.containsMouse || root.expanded ? "#4433222A" : "transparent"
            anchors.centerIn: parent

            Kirigami.Icon {
                anchors.centerIn: parent
                width: 19; height: 19
                source: "configure"
                color: "#FFFFFF"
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
