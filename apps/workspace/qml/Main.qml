import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtCore

ApplicationWindow {
    id: win
    width: 1120; height: 760
    minimumWidth: 900; minimumHeight: 640
    visible: true
    title: pageTitle + " · DylanOS"
    font.family: Theme.fontFamily; font.pixelSize: 14
    // Ventana DylanOS Shell: sin decoración de KWin. El título vive en la
    // barra superior propia y los controles (cerrar/minimizar/maximizar)
    // son parte del frontend, como en Explorer y Configuration.
    color: "transparent"
    flags: Qt.Window | Qt.FramelessWindowHint
    readonly property int radius: Theme.radiusWindow
    property string page: initialPage
    SystemPalette { id: systemPalette; colorGroup: SystemPalette.Active }
    readonly property bool dark: systemPalette.window.hsvValue < 0.5
    readonly property var names: ({welcome:"Bienvenido", files:"Archivos", notes:"Notas", dev:"Desarrollo", monitor:"Monitor", settings:"Ajustes"})
    readonly property string pageTitle: names[page] || "DylanOS"
    readonly property var symbols: ({welcome:"✦", files:"▤", notes:"▥", dev:"⌘", monitor:"◴", settings:"⚙"})
    palette.window: win.color
    palette.windowText: dark ? Theme.textDark : Theme.textLight
    palette.text: dark ? Theme.textDark : Theme.textLight
    palette.buttonText: dark ? Theme.textDark : Theme.textLight
    palette.base: dark ? Theme.baseDark : Theme.baseLight
    palette.button: dark ? Theme.buttonDark : Theme.buttonLight
    palette.mid: dark ? Theme.midDark : Theme.midLight
    palette.highlight: Theme.highlight
    palette.highlightedText: Theme.highlightText
    palette.placeholderText: dark ? Theme.placeholderDark : Theme.placeholderLight
    onClosing: function(close) { if (page === "notes" && content.item) close.accepted = content.item.flush() }

    // Retained for internal navigation/QA; app launchers create separate processes.
    function changePage(key) {
        if (!names[key]) return
        if (page === "notes" && content.item && !content.item.flush()) return
        page = key
    }
    Connections {
        target: backend
        function onMessage(text) { toastLabel.text = text; toast.open(); toastTimer.restart() }
    }
    Shortcut { sequence: "Ctrl+W"; onActivated: win.close() }
    Rectangle {
        id: frame
        anchors.fill: parent
        radius: win.radius
        clip: true
        color: win.dark ? Theme.windowBgDark : Theme.windowBgLight
        border.width: 1
        border.color: win.dark ? Theme.windowBorderDark : Theme.windowBorderLight

        Rectangle {
            id: chrome
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
            height: 78
            gradient: Gradient {
                GradientStop { position: 0; color: win.dark ? Theme.chromeTopDark : Theme.chromeTopLight }
                GradientStop { position: 1; color: win.dark ? Theme.chromeBottomDark : Theme.chromeBottomLight }
            }
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: win.dark ? "#1affffff" : "#30ffffff" }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.dark ? Theme.accentStrong : win.palette.mid }
        RowLayout {
            anchors.fill: parent; spacing: 14
            anchors.leftMargin: 20; anchors.rightMargin: 28
            // Controles de ventana integrados (a la izquierda, estilo DylanOS)
            Row {
                spacing: 8
                Layout.alignment: Qt.AlignVCenter
                Rectangle {
                    width: 13; height: 13; radius: 13
                    color: closeBtn.containsMouse ? Theme.closeHover : Theme.closeNormal
                    Accessible.name: "Cerrar"; Accessible.role: Accessible.Button
                    Rectangle { anchors.centerIn: parent; visible: closeBtn.containsMouse; width: 6; height: 1.6; radius: 1; color: Theme.closeInner }
                    MouseArea { id: closeBtn; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.close() }
                }
                Rectangle {
                    width: 13; height: 13; radius: 13
                    color: minBtn.containsMouse ? Theme.minHover : Theme.minNormal
                    Accessible.name: "Minimizar"; Accessible.role: Accessible.Button
                    Rectangle { anchors.centerIn: parent; visible: minBtn.containsMouse; width: 6; height: 1.6; radius: 1; color: Theme.minInner }
                    MouseArea { id: minBtn; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.showMinimized() }
                }
                Rectangle {
                    width: 13; height: 13; radius: 13
                    color: maxBtn.containsMouse ? Theme.maxHover : Theme.maxNormal
                    Accessible.name: "Maximizar"; Accessible.role: Accessible.Button
                    Rectangle {
                        anchors.centerIn: parent
                        visible: maxBtn.containsMouse && win.visibility !== Window.Maximized
                        width: 5; height: 5; radius: 1; color: Theme.maxInner
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        visible: maxBtn.containsMouse && win.visibility === Window.Maximized
                        width: 7; height: 7; radius: 1; color: Theme.maxInner
                        Rectangle { anchors.centerIn: parent; width: 4; height: 4; radius: 1; color: maxBtn.containsMouse ? Theme.maxHover : Theme.maxNormal }
                    }
                    MouseArea { id: maxBtn; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.visibility === Window.Maximized ? win.showNormal() : win.showMaximized() }
                }
            }

            Rectangle {
                Layout.leftMargin: 8; width: 42; height: 42; radius: 14
                color: Theme.tint(win.dark ? "#46232f" : "#f8dfe6"); border.color: Theme.tint(win.dark ? "#69404d" : "#edc5d0")
                Label { anchors.centerIn: parent; text: win.symbols[win.page]; color: win.dark ? Theme.accentStrong : Theme.accent; font.pixelSize: 24 }
            }
            ColumnLayout {
                spacing: 3
                Label { text: win.pageTitle; font.pixelSize: 18; font.weight: Font.DemiBold }
                Label { text: "DYLANOS"; color: win.palette.placeholderText; font.pixelSize: 9; font.letterSpacing: 2 }
            }
            Item { Layout.fillWidth: true }
            ActionButton {
                text: win.dark ? "Modo claro en DylanOS Configuration" : "Modo oscuro en DylanOS Configuration"
                onClicked: backend.theme(win.dark ? "Light" : "Dark")
                Accessible.name: "Cambiar apariencia de esta aplicación"
            }
        }

        // Arrastre de la ventana desde la barra y doble clic para maximizar.
        MouseArea {
            anchors.fill: chrome
            z: -1
            onPressed: win.startSystemMove()
            onDoubleClicked: win.visibility === Window.Maximized ? win.showNormal() : win.showMaximized()
        }
        }

        Loader {
            id: content
            anchors.top: chrome.bottom
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            anchors.margins: 28
            source: ({welcome:"WelcomePage.qml", files:"FilesPage.qml", notes:"NotesPage.qml", dev:"DevPage.qml", monitor:"MonitorPage.qml", settings:"SettingsPage.qml"})[win.page]
            onLoaded: reveal.restart()
            NumberAnimation { id: reveal; target: content; property: "opacity"; from: 0; to: 1; duration: 180 }
        }
    }

    Popup {
        id: toast
        x: Math.max(16, (win.width - width) / 2); y: win.height - height - 115
        width: Math.min(650, win.width - 40); padding: 16
        background: Rectangle { color: win.palette.button; border.color: Theme.tokens.semantic.border; radius: Theme.radiusCard }
        contentItem: Label { id: toastLabel; wrapMode: Text.Wrap; Accessible.role: Accessible.AlertMessage; color: win.palette.text }
    }
    Timer { id: toastTimer; interval: 6500; onTriggered: toast.close() }
}
