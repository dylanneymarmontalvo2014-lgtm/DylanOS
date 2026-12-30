import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Window
import ThemeTokens

ApplicationWindow {
    id: window
    visible: true
    // Ventana DylanOS: nunca a pantalla completa. Antes se forzaba
    // `visibility: Window.FullScreen` sobre una ventana frameless y sin ningún
    // control de ventana, así que el App Center ocupaba todo el escritorio sin
    // forma visible de cerrarlo, minimizarlo ni moverlo. Ahora es una ventana
    // normal con semáforos integrados, como la calculadora y el Explorer.
    width: 1280
    height: 800
    minimumWidth: 940
    minimumHeight: 600
    title: "App Center · DylanOS"
    flags: Qt.Window | Qt.FramelessWindowHint
    SystemPalette { id: systemPalette; colorGroup: SystemPalette.Active }
    readonly property bool dark: systemPalette.window.hsvValue < 0.5
    readonly property color foreground: dark ? "#f4eeee" : "#211a1b"
    readonly property color secondaryText: dark ? window.secondaryText : "#655b5d"
    readonly property color panelColor: dark ? "#0a080c" : "#f4f1f1"
    color: "transparent"
    font.family: "Inter"

    readonly property bool maximized: visibility === Window.Maximized || visibility === Window.FullScreen
    // Color de énfasis del sistema (Configuration → Personalización); los
    // tonos crimson del diseño se trasladan a su familia con ThemeTokens.tint().
    readonly property color accent: ThemeTokens.accent
    // Cuadrícula adaptable: en ventanas pequeñas caben menos columnas y filas,
    // así que cada página muestra menos aplicaciones y el resto se desplaza.
    readonly property int columns: width >= 1600 ? 8 : (width >= 1200 ? 6 : 4)
    readonly property int rows: height >= 820 ? 3 : 2
    readonly property int rowHeight: 146
    readonly property int pageSize: columns * rows
    property int currentPage: 0
    property int totalPages: 1
    property var pageItems: []
    property int pendingIndex: -1

    function reload() {
        totalPages = Math.max(1, appModel.pageCount(pageSize))
        currentPage = Math.min(currentPage, totalPages - 1)
        pageItems = appModel.itemsForPage(currentPage, pageSize)
        var next = pendingIndex
        pendingIndex = -1
        var desired = next >= 0 ? next : 0
        grid.currentIndex = pageItems.length ? Math.max(0, Math.min(desired, pageItems.length - 1)) : -1
    }

    function goToPage(page, targetIndex) {
        if (page < 0 || page >= totalPages) return
        currentPage = page
        pendingIndex = (targetIndex === undefined || targetIndex < 0) ? -1 : targetIndex
        reload()
        reveal.restart()
    }

    function applySearch(text) {
        appModel.setFilter(text)
        currentPage = 0
        reload()
    }

    // pageSize depends on both the available width and height. Rebuild the
    // current slice after a resize or display-resolution change so paging
    // cannot keep stale rows or point past the end of the filtered list.
    onWidthChanged: Qt.callLater(reload)
    onHeightChanged: Qt.callLater(reload)

    // Mantiene visible la celda enfocada al navegar con el teclado. En pantallas
    // pequeñas la cuadrícula no cabe y sin esto el foco se salía de la vista al
    // usar las flechas o AvPág/RePág. Qt.callLater espera a que GridView cree el
    // delegado antes de medir su posición.
    function revealCell(index) {
        if (index < 0) return
        Qt.callLater(function() {
            var item = grid.itemAtIndex(index)
            if (!item) return
            var top = item.mapToItem(scroller.contentItem, 0, 0).y
            var bottom = top + item.height
            var margin = 20
            var maxY = Math.max(0, scroller.contentHeight - scroller.height)
            if (top < scroller.contentY + margin)
                scroller.contentY = Math.max(0, top - margin)
            else if (bottom > scroller.contentY + scroller.height - margin)
                scroller.contentY = Math.min(maxY, bottom - scroller.height + margin)
        })
    }

    Component.onCompleted: {
        reload()
        searchField.forceActiveFocus()
    }

    Connections {
        target: appModel
        function onModelReset() { window.reload() }
        function onLaunchSucceeded() { window.close() }
        function onLaunchFailed(message) { errorLabel.text = message; errorPopup.open() }
    }

    Shortcut { sequence: "Escape"; onActivated: window.close() }
    Shortcut { sequence: "Ctrl+F"; onActivated: { searchField.forceActiveFocus(); searchField.selectAll() } }
    // Las flechas las maneja el GridView (celda a celda y cambio de página en
    // los bordes); un Shortcut de ventana se comería esas teclas antes de que
    // la cuadrícula pudiera navegar.

    // Superficie principal Crimson.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: (window.dark ? "#0d090d" : "#fffdfd") }
            GradientStop { position: 0.35; color: (window.dark ? ThemeTokens.tint("#220912") : "#f4eeee") }
            GradientStop { position: 0.65; color: (window.dark ? ThemeTokens.tint("#14050a") : "#eee8e9") }
            GradientStop { position: 1.0; color: (window.dark ? "#080608" : "#f6f3f3") }
        }
    }

    // Barra de ventana DylanOS. La ventana no tiene decoración de KWin, así que
    // los semáforos y el arrastre viven aquí: sin ellos la app se quedaba sin
    // ninguna forma de cerrarse (antes era además FullScreen permanente).
    Item {
        id: titleBar
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: 40
        z: 20

        DragHandler { target: null; onActiveChanged: if (active) window.startSystemMove() }

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Rectangle {
                width: 12; height: 12; radius: 12
                color: closeBtn.containsMouse ? "#ff766d" : "#ff5f57"
                Accessible.name: "Cerrar"; Accessible.role: Accessible.Button
                MouseArea { id: closeBtn; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: window.close() }
            }
            Rectangle {
                width: 12; height: 12; radius: 12
                color: minBtn.containsMouse ? "#ffd066" : "#febc2e"
                Accessible.name: "Minimizar"; Accessible.role: Accessible.Button
                MouseArea { id: minBtn; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: window.showMinimized() }
            }
            Rectangle {
                width: 12; height: 12; radius: 12
                color: maxBtn.containsMouse ? "#48dc60" : "#28c840"
                Accessible.name: "Maximizar"; Accessible.role: Accessible.Button
                MouseArea { id: maxBtn; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: window.maximized ? window.showNormal() : window.showMaximized() }
            }
        }
    }

    // El contenido completo vive dentro de un Flickable: cuando la ventana es
    // más baja que la cuadrícula (pantallas pequeñas), la página se desplaza
    // con la rueda, el trackpad, el teclado o la barra lateral en lugar de
    // recortarse. `contentHeight` cubre al menos la altura visible, de modo que
    // la paginación sigue anclada abajo cuando todo cabe.
    Flickable {
        id: scroller
        anchors.fill: parent
        // El contenido empieza bajo la barra de ventana: si no, los semáforos
        // se dibujarían encima de la cuadrícula y el buscador.
        anchors.topMargin: titleBar.height + 8
        anchors.bottomMargin: 110
        anchors.leftMargin: Math.max(32, (window.width - 1280) / 2)
        anchors.rightMargin: Math.max(32, (window.width - 1280) / 2)
        contentWidth: width
        contentHeight: Math.max(height, mainLayout.implicitHeight)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ScrollBar.vertical: ScrollBar {
            id: verticalBar
            policy: ScrollBar.AsNeeded
            width: 10

            contentItem: Rectangle {
                implicitWidth: 6
                radius: 3
                color: verticalBar.pressed ? window.accent : ThemeTokens.tint("#8c2038")
            }

            background: Rectangle {
                implicitWidth: 6
                radius: 3
                color: (window.dark ? ThemeTokens.tint("#1f1016") : "#e9e3e4")
            }
        }

        ColumnLayout {
            id: mainLayout
            width: scroller.width
            height: scroller.contentHeight
            spacing: 16

            // Top Search Bar (Image 1 style: centered pill with red outline)
            Rectangle {
                id: searchBarContainer
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 380
                implicitHeight: 42
                radius: 21
                color: ThemeTokens.tint("#d01c0f16")
                border.color: searchField.activeFocus ? window.accent : ThemeTokens.tint("#722533")
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 14
                    spacing: 8

                    Text {
                        text: "⌕"
                        color: window.accent
                        font.pixelSize: 18
                        font.bold: true
                    }

                    TextField {
                        id: searchField
                        Layout.fillWidth: true
                        placeholderText: ""
                        color: "white"
                        font.pixelSize: 14
                        background: null
                        selectByMouse: true
                        selectionColor: accent
                        onTextChanged: applySearch(text)
                        onAccepted: { if (pageItems.length > 0) appModel.launchApp(pageItems[0].desktopId) }
                        Keys.onDownPressed: grid.forceActiveFocus()
                    }
                }
            }

            Item { Layout.fillHeight: true }

            // Cuadrícula de aplicaciones (columnas x filas según la ventana).
            GridView {
                id: grid
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.min(mainLayout.width, 1280)
                Layout.preferredHeight: window.rows * window.rowHeight
                cellWidth: width / window.columns
                cellHeight: window.rowHeight
                model: pageItems
                interactive: false
                keyNavigationEnabled: true
                clip: false
                // Al mover la selección con el teclado, desplaza la vista para
                // que el elemento enfocado nunca quede fuera de pantalla.
                onCurrentIndexChanged: window.revealCell(currentIndex)

                delegate: ItemDelegate {
                    id: tile
                    required property var modelData
                    required property int index
                    width: grid.cellWidth
                    height: grid.cellHeight
                    onClicked: {
                        grid.forceActiveFocus()
                        grid.currentIndex = index
                        appModel.launchApp(modelData.desktopId)
                    }
                    Accessible.name: modelData.name

                    background: Rectangle {
                        radius: 16
                        color: tile.hovered || (grid.activeFocus && grid.currentIndex === tile.index) ? "#28ffffff" : "transparent"
                        border.color: grid.activeFocus && grid.currentIndex === tile.index ? window.accent : "transparent"
                    }

                    contentItem: ColumnLayout {
                        spacing: 8
                        anchors.centerIn: parent

                        // Icon Container (squircle style)
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 68
                            Layout.preferredHeight: 68

                            Rectangle {
                                anchors.fill: parent
                                radius: 16
                                color: (window.dark ? "#18141d" : window.foreground)
                                opacity: 0.3
                            }

                            Image {
                                anchors.fill: parent
                                source: "image://icon/" + modelData.icon
                                fillMode: Image.PreserveAspectFit
                                mipmap: true
                            }
                        }

                        // App Label
                        Label {
                            text: modelData.name
                            color: window.foreground
                            font.pixelSize: 12
                            font.weight: Font.Normal
                            Layout.preferredWidth: grid.cellWidth - 12
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }
                }

                Keys.onReturnPressed: { if (currentIndex >= 0 && currentIndex < pageItems.length) appModel.launchApp(pageItems[currentIndex].desktopId) }
                Keys.onEnterPressed: { if (currentIndex >= 0 && currentIndex < pageItems.length) appModel.launchApp(pageItems[currentIndex].desktopId) }
                // Izquierda/derecha mueven la selección celda a celda; en los
                // bordes cambian de página conservando la fila actual.
                Keys.onLeftPressed: {
                    if (currentIndex < 0) return
                    var row = Math.floor(currentIndex / columns)
                    if (currentIndex % columns === 0)
                        goToPage(currentPage - 1, row * columns + columns - 1)
                    else
                        currentIndex--
                }
                Keys.onRightPressed: {
                    if (currentIndex < 0) {
                        goToPage(currentPage + 1, 0)
                        return
                    }
                    var row = Math.floor(currentIndex / columns)
                    if (currentIndex % columns === columns - 1 || currentIndex === pageItems.length - 1)
                        goToPage(currentPage + 1, row * columns)
                    else
                        currentIndex++
                }
                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_PageDown) {
                        event.accepted = true
                        goToPage(currentPage + 1, grid.currentIndex)
                    } else if (event.key === Qt.Key_PageUp) {
                        event.accepted = true
                        goToPage(currentPage - 1, grid.currentIndex)
                    }
                }

                Label {
                    anchors.centerIn: parent
                    visible: pageItems.length === 0
                    text: "No se encontraron aplicaciones coincidentes."
                    color: window.secondaryText
                    font.pixelSize: 16
                }
            }

            Item { Layout.fillHeight: true }

            // Pagination Dots (. . . • . .) exactly as in Image 1
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 8

                Repeater {
                    model: Math.max(1, window.totalPages)
                    delegate: Rectangle {
                        required property int index
                        readonly property bool isCurrent: index === window.currentPage

                        width: isCurrent ? 18 : 6
                        height: 6
                        radius: 3
                        color: isCurrent ? window.accent : ThemeTokens.tint("#55202c")

                        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 180 } }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: window.goToPage(index)
                        }
                    }
                }
            }
        }
    }

    NumberAnimation { id: reveal; target: grid; property: "opacity"; from: 0.3; to: 1; duration: 150 }

    Popup {
        id: errorPopup
        anchors.centerIn: parent
        width: Math.min(480, window.width - 60)
        padding: 24
        background: Rectangle { color: (window.dark ? "#29222d" : "#ffffff"); radius: 20; border.color: (window.dark ? ThemeTokens.tint("#eb607e") : ThemeTokens.tint("#d19ca5")) }
        contentItem: Label { id: errorLabel; color: "white"; wrapMode: Text.Wrap }
    }
}
