import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Cuentas: usuario real (passwd, grupo sudo, foto de ~/.face o
// AccountsService), gestión nativa de usuarios y acciones de sesión.
ScrollView {
    id: root
    anchors.fill: parent
    contentWidth: availableWidth

    property var user: System.userInfo()

    Column {
        x: 32
        y: 4
        width: root.width - 64
        spacing: 16

        Rectangle {
            width: parent.width
            height: 112
            radius: Theme.radiusCard
            color: Theme.c.surface
            border.width: 1
            border.color: Theme.c.border

            Rectangle {
                id: avatar
                anchors.left: parent.left
                anchors.leftMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                width: 72
                height: 72
                radius: 36
                gradient: Gradient {
                    GradientStop { position: 0; color: "#ff3a4d" }
                    GradientStop { position: 1; color: "#7d0a16" }
                }
                Text {
                    anchors.centerIn: parent
                    visible: photo.status !== Image.Ready
                    text: (root.user.fullName || root.user.name || "?").charAt(0).toUpperCase()
                    font.pixelSize: 28
                    color: "#ffffff"
                }
                Image {
                    id: photo
                    anchors.fill: parent
                    source: root.user.avatar || ""
                    sourceSize: Qt.size(144, 144)
                    smooth: true
                    // El proveedor image://avatar ya la entrega recortada en círculo.
                    visible: status === Image.Ready
                }
            }
            Column {
                anchors.left: avatar.right
                anchors.leftMargin: 20
                anchors.right: manageButton.left
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                Text { width: parent.width; text: root.user.fullName || root.user.name || "—"; font.pixelSize: 20; color: Theme.c.text; elide: Text.ElideRight }
                Text {
                    width: parent.width
                    text: "@" + (root.user.name || "") + " · " + (root.user.admin ? "Administrador" : "Usuario estándar")
                    font.pixelSize: 13
                    color: Theme.c.textDim
                    elide: Text.ElideRight
                }
            }
            ActionButton {
                id: manageButton
                anchors.right: parent.right
                anchors.rightMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                text: "Gestionar usuarios"
                onClicked: System.openKcm(["kcm_users"])
            }
        }

        Text { text: "Inicio de sesión"; font.pixelSize: 18; color: Theme.c.text }

        GroupBox {
            width: parent.width
            RowItem {
                width: parent.width
                icon: "lock"
                title: "Contraseña"
                desc: "Se cambia en el módulo de usuarios, que pide la actual"
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Cambiar"
                    onClicked: System.openKcm(["kcm_users"])
                }
            }
            RowItem {
                width: parent.width
                icon: "image"
                title: "Foto de perfil"
                desc: root.user.avatar ? "Se muestra en la pantalla de acceso y en el menú" : "Sin foto: se usa tu inicial"
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Cambiar"
                    onClicked: System.openKcm(["kcm_users"])
                }
            }
            RowItem {
                width: parent.width
                icon: "monitor"
                title: "Pantalla de acceso"
                desc: "Fondo, widgets y atajos del login de DylanOS"
                last: true
                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Personalizar"
                    icon: "chevron-right"
                    onClicked: Window.window.go("login-manager")
                }
            }
        }

        Text { text: "Sesión"; font.pixelSize: 18; color: Theme.c.text }

        Row {
            spacing: 10
            ActionButton {
                text: "Bloquear"
                icon: "lock"
                onClicked: System.lockScreen()
            }
            ActionButton {
                text: "Cerrar sesión"
                icon: "log-out"
                variant: "danger"
                onClicked: confirmLogout.open()
            }
        }
    }

    Dlg {
        id: confirmLogout
        title: "¿Cerrar sesión?"
        width: 420
        Text {
            width: parent.width
            text: "Se cerrará la sesión actual de Plasma. Las aplicaciones abiertas se cerrarán."
            font.pixelSize: 14
            color: Theme.c.textDim
            wrapMode: Text.WordWrap
        }
        actions: [
            ActionButton {
                text: "Cancelar"
                onClicked: confirmLogout.close()
            },
            ActionButton {
                text: "Cerrar sesión"
                variant: "primary"
                onClicked: {
                    confirmLogout.close()
                    // En Qt 6 el binario es qdbus6; "qdbus" no existe en DylanOS y el
                    // botón de cerrar sesión fallaba sin avisar. Se prueban ambos
                    // nombres para no depender del que instale la imagen.
                    var dbus = System.has("qdbus6") ? "qdbus6" : "qdbus"
                    System.launchDetached(dbus, ["org.kde.ksmserver", "/KSMServer", "logout", "0", "2", "0"])
                }
            }
        ]
    }
}
