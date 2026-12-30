import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Ventana principal de DylanOS Configuration: barra lateral + páginas.
Window {
    id: window
    width: 1280
    height: 800
    minimumWidth: 880
    minimumHeight: 640
    visible: true
    title: "DylanOS Configuration"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    Component.onCompleted: {
        Theme.dark = Qt.binding(function () { return System.dark })
        Theme.compact = Qt.binding(function () { return window.compact })
    }

    // Compacto: la barra lateral colapsa a iconos para liberar contenido.
    readonly property bool compact: width < 1024
    readonly property int sidebarW: window.compact ? 92 : Theme.sidebarWidth
    readonly property int headerPad: window.compact ? 16 : 32

    property string route: startPage
    property string tab: ""
    property var history: [{ route: startPage, tab: "" }]
    readonly property bool canBack: history.length > 1

    function go(target, targetTab) {
        const nextTab = targetTab || ""
        // Al navegar se limpia el campo; su onTextChanged vacía searchQuery.
        searchField.text = ""
        searchQuery = ""
        const current = history[history.length - 1]
        if (current && current.route === target && (current.tab || "") === nextTab)
            return
        history = history.concat([{ route: target, tab: nextTab }])
        route = target
        tab = nextTab
    }
    function back() {
        if (history.length <= 1)
            return
        const next = history.slice(0, -1)
        history = next
        const prev = next[next.length - 1]
        route = prev.route
        tab = prev.tab || ""
    }

    // --- Navegación del prototipo (data/demo.ts) ---
    readonly property var navModel: [
        { id: "system", title: "Sistema", sub: "Información y actualizaciones", icon: "monitor", color: "#d4202f", sidebar: true, keywords: "inicio resumen dispositivo" },
        { id: "bluetooth", title: "Bluetooth y dispositivos", sub: "Dispositivos, impresoras, mouse", icon: "bluetooth", color: "#2f7be8", sidebar: true, keywords: "emparejar auriculares teclado" },
        { id: "network", title: "Red e Internet", sub: "Wi-Fi, Ethernet, VPN", icon: "wifi", color: "#7b4fe0", sidebar: true, keywords: "wifi ethernet conexión vpn proxy" },
        { id: "personalization", title: "Personalización", sub: "Fondo, temas, colores, pantalla", icon: "palette", color: "#e8702a", sidebar: true, keywords: "apariencia tema color fondo escritorio paneles iconos fuente wallpaper" },
        { id: "crimson-glass", title: "Crimson Glass", sub: "Cristal, desenfoque y efectos globales", icon: "sliders-horizontal", color: "#dc143c", sidebar: false, parent: "personalization", keywords: "apariencia cristal glass transparencia desenfoque blur reflejos sombras ventanas compositor" },
        { id: "login-manager", title: "Pantalla de acceso", sub: "Login, fondo, widgets y atajos", icon: "lock", color: "#dc143c", sidebar: false, parent: "personalization", keywords: "login acceso bloqueo sddm greeter fondo widgets atajos crimson glass color" },
        { id: "apps", title: "Aplicaciones", sub: "Aplicaciones instaladas y predeterminadas", icon: "layout-grid", color: "#d4202f", sidebar: true, keywords: "navegador correo predeterminadas instaladas" },
        { id: "accounts", title: "Cuentas", sub: "Tu cuenta, sincronización, familia", icon: "user", color: "#d4202f", sidebar: true, keywords: "usuario perfil sesión inicio" },
        { id: "datetime", title: "Hora e idioma", sub: "Fecha, hora, región, idioma", icon: "globe", color: "#1f9aa6", sidebar: true, keywords: "zona horaria teclado formato región" },
        { id: "privacy", title: "Privacidad y seguridad", sub: "Permisos, cámara, micrófono", icon: "shield", color: "#4a55c8", sidebar: true, keywords: "bloqueo ubicación permisos seguridad" },
        { id: "power", title: "Energía y batería", sub: "Modo de energía, batería, suspensión", icon: "battery", color: "#4caf50", sidebar: true, keywords: "suspensión tapa ahorro" },
        { id: "accessibility", title: "Accesibilidad", sub: "Lectores, contraste, subtítulos", icon: "accessibility", color: "#2f7be8", sidebar: true, keywords: "contraste texto movimiento teclado" },
        { id: "updates", title: "Sistema y actualizaciones", sub: "Actualizaciones, copias de seguridad", icon: "settings-2", color: "#d4202f", sidebar: true, keywords: "actualizar copia respaldo" },
        { id: "about", title: "Acerca de DylanOS", sub: "Información del sistema", icon: "info", color: "#d4202f", sidebar: true, keywords: "versión debian kde plasma kernel procesador memoria" },
        { id: "display", title: "Pantalla", sub: "Brillo, escala, resolución", icon: "sun", color: "#e8702a", sidebar: false, parent: "system", keywords: "monitor resolución escala brillo orientación frecuencia luz nocturna" },
        { id: "sound", title: "Sonido", sub: "Volumen, salida, entrada", icon: "volume-2", color: "#d4202f", sidebar: false, parent: "system", keywords: "volumen micrófono altavoces silenciar" },
        { id: "notifications", title: "Notificaciones", sub: "Alertas y notificaciones", icon: "bell", color: "#d4202f", sidebar: false, parent: "system", keywords: "no molestar concentración alertas" },
        { id: "storage", title: "Almacenamiento", sub: "Uso de discos y limpieza", icon: "hard-drive", color: "#d4202f", sidebar: false, parent: "system", keywords: "disco limpieza espacio" },
        { id: "gaming", title: "Gaming", sub: "Catálogo, perfiles y rendimiento", icon: "gamepad-2", color: "#dc143c", sidebar: true, keywords: "juegos steam lutris proton wine mangohud gamemode streaming emulación" },
        { id: "iot", title: "IoT & Embedded Systems", sub: "Dispositivos, firmware y automatización", icon: "cpu", color: "#dc143c", sidebar: true, keywords: "iot embedded arduino esp32 microcontrolador mqtt serial electrónica" }
    ]

    // Ajustes concretos que la búsqueda encuentra aunque no estén en el título
    // de la página; cada uno lleva a la página (y pestaña) que lo controla.
    readonly property var searchOptions: [
        { label: "Modo oscuro", route: "personalization", tab: "Apariencia" },
        { label: "Color de énfasis", route: "personalization", tab: "Apariencia" },
        { label: "Tema de iconos", route: "personalization", tab: "Apariencia" },
        { label: "Fondo de pantalla", route: "personalization", tab: "Fondo de pantalla" },
        { label: "Comportamiento del escritorio", route: "personalization", tab: "Escritorio" },
        { label: "Crimson Glass", route: "crimson-glass" },
        { label: "Desenfoque de fondo", route: "crimson-glass" },
        { label: "Modo de bajo consumo gráfico", route: "crimson-glass" },
        { label: "Pantalla de acceso", route: "login-manager" },
        { label: "Widgets del login", route: "login-manager" },
        { label: "Atajos del login", route: "login-manager" },
        { label: "Navegador web predeterminado", route: "apps", tab: "Predeterminadas" },
        { label: "Aplicaciones instaladas", route: "apps", tab: "Instaladas" },
        { label: "Redes Wi-Fi disponibles", route: "network" },
        { label: "Dirección IP y DNS", route: "network" },
        { label: "Olvidar red Wi-Fi", route: "network" },
        { label: "Emparejar dispositivo Bluetooth", route: "bluetooth" },
        { label: "Brillo", route: "display" },
        { label: "Luz nocturna", route: "display" },
        { label: "Resolución", route: "display" },
        { label: "Frecuencia de actualización", route: "display" },
        { label: "Escala de pantalla", route: "display" },
        { label: "Orientación de la pantalla", route: "display" },
        { label: "Volumen", route: "sound" },
        { label: "Dispositivo de salida", route: "sound" },
        { label: "Micrófono", route: "sound" },
        { label: "Probar altavoces", route: "sound" },
        { label: "No molestar", route: "notifications" },
        { label: "Posición de las notificaciones", route: "notifications" },
        { label: "Sonidos de notificaciones", route: "notifications" },
        { label: "Bloqueo automático", route: "privacy" },
        { label: "Bloquear al reanudar", route: "privacy" },
        { label: "Cámara en uso", route: "privacy" },
        { label: "Historial de actividad", route: "privacy" },
        { label: "Perfil de energía", route: "power" },
        { label: "Suspensión", route: "power" },
        { label: "Apagar la pantalla", route: "power" },
        { label: "Tapa del portátil", route: "power" },
        { label: "Botón de encendido", route: "power" },
        { label: "Salud de la batería", route: "power" },
        { label: "Zona horaria", route: "datetime" },
        { label: "Hora automática", route: "datetime" },
        { label: "Idioma", route: "datetime" },
        { label: "Distribución del teclado", route: "datetime" },
        { label: "Lupa de pantalla", route: "accessibility" },
        { label: "Reducir movimiento", route: "accessibility" },
        { label: "Tamaño del puntero", route: "accessibility" },
        { label: "Teclas especiales", route: "accessibility" },
        { label: "Contraste alto", route: "accessibility" },
        { label: "Lector de pantalla", route: "accessibility" },
        { label: "Liberar espacio", route: "storage" },
        { label: "Vaciar la papelera", route: "storage" },
        { label: "Contraseña", route: "accounts" },
        { label: "Foto de perfil", route: "accounts" },
        { label: "Cerrar sesión", route: "accounts" },
        { label: "Actualizaciones automáticas", route: "updates" },
        { label: "Copias de seguridad", route: "updates" }
    ]

    property string searchQuery: ""
    readonly property var filteredNav: {
        const q = searchQuery.toLowerCase()
        if (q === "")
            return navModel
        return navModel.filter(function (n) {
            return (n.title + " " + n.sub + " " + n.keywords).toLowerCase().includes(q)
        })
    }
    readonly property var filteredOptions: {
        const q = searchQuery.toLowerCase()
        if (q === "")
            return []
        return searchOptions.filter(function (o) { return o.label.toLowerCase().includes(q) })
    }

    function navEntry(routeId) {
        for (let i = 0; i < navModel.length; i++)
            if (navModel[i].id === routeId)
                return navModel[i]
        return null
    }
    // Resultados de búsqueda: páginas y, debajo, ajustes concretos.
    readonly property var searchResults: {
        const pages = filteredNav.map(function (n) {
            return { id: n.id, tab: "", title: n.title, sub: n.sub, icon: n.icon, color: n.color }
        })
        const options = filteredOptions.map(function (o) {
            const page = navEntry(o.route) || {}
            return { id: o.route, tab: o.tab || "", title: o.label, sub: "En " + (page.title || o.route),
                     icon: page.icon || "search", color: page.color || "#d4202f" }
        })
        return pages.concat(options)
    }
    // Las páginas sin entrada propia en la barra lateral resaltan su sección.
    readonly property string sidebarRoute: {
        const e = navEntry(route)
        return e && e.parent ? e.parent : route
    }

    function pageTitle(routeId) {
        for (let i = 0; i < navModel.length; i++)
            if (navModel[i].id === routeId)
                return navModel[i].title
        return routeId
    }
    function pageSub(routeId) {
        for (let i = 0; i < navModel.length; i++)
            if (navModel[i].id === routeId)
                return navModel[i].sub
        return ""
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusWindow
        border.width: 1
        border.color: Theme.c.border
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.c.winBgTop }
            GradientStop { position: 0.55; color: Theme.c.winBgMid }
            GradientStop { position: 1.0; color: Theme.c.winBgBottom }
        }
    }

    Row {
        anchors.fill: parent

        Rectangle {
            width: window.sidebarW
            height: parent.height
            color: Theme.c.sidebar

            Column {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 16
                anchors.bottomMargin: 16

                WindowControls {
                    onCloseClicked: window.close()
                    onMinimizeClicked: window.showMinimized()
                    onMaximizeClicked: window.visibility === Window.Maximized ? window.showNormal() : window.showMaximized()
                }

                SearchField {
                    id: searchField
                    visible: !window.compact
                    width: parent.width
                    placeholder: "Buscar en configuración"
                    onTextChanged: {
                        if (text !== window.searchQuery)
                            window.searchQuery = text
                    }
                    onAccepted: {
                        if (window.searchResults.length > 0)
                            window.go(window.searchResults[0].id, window.searchResults[0].tab)
                    }
                }

                Item { width: 1; height: 14 }

                ListView {
                    id: navList
                    width: parent.width
                    height: parent.height - (window.compact ? 36 : 76)
                    clip: true
                    spacing: 2
                    model: window.searchQuery === ""
                           ? window.navModel.filter(function (n) { return n.sidebar })
                           : window.searchResults
                    delegate: NavRow {
                        required property var modelData
                        width: navList.width
                        compact: window.compact
                        icon: modelData.icon
                        iconColor: modelData.color
                        title: modelData.title
                        sub: modelData.sub
                        active: window.searchQuery === "" && window.sidebarRoute === modelData.id
                        onClicked: window.go(modelData.id, modelData.tab || "")
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 24
                        visible: window.searchQuery !== "" && window.searchResults.length === 0
                        text: "Sin resultados para «" + window.searchQuery + "»"
                        font.pixelSize: 13
                        color: Theme.c.textDim
                    }
                }
            }
        }

        Column {
            width: parent.width - window.sidebarW
            height: parent.height

            Item {
                id: header
                width: parent.width
                height: 78

                Rectangle {
                    id: backBtn
                    visible: window.canBack && window.route !== "system"
                    width: 36
                    height: 36
                    radius: 18
                    color: Theme.c.surfaceStrong
                    anchors.left: parent.left
                    anchors.leftMargin: window.headerPad
                    anchors.verticalCenter: parent.verticalCenter
                    LucideIcon { anchors.centerIn: parent; name: "arrow-left"; color: Theme.c.text; size: 18 }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: window.back()
                    }
                }

                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: backBtn.visible ? window.headerPad + 48 : window.headerPad
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        text: window.route === "system" ? "Configuración del sistema" : window.pageTitle(window.route)
                        font.pixelSize: 24
                        color: Theme.c.text
                    }
                    Text {
                        visible: window.route !== "system"
                        text: window.pageSub(window.route)
                        font.pixelSize: 13
                        color: Theme.c.textDim
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    z: -1
                    onPressed: window.startSystemMove()
                }
            }

            Loader {
                id: pageLoader
                width: parent.width
                height: parent.height - header.height
                source: {
                    switch (window.route) {
                    case "system": return Qt.resolvedUrl("pages/SystemPage.qml")
                    case "about": return Qt.resolvedUrl("pages/AboutPage.qml")
                    case "personalization": return Qt.resolvedUrl("pages/PersonalizationPage.qml")
                    case "crimson-glass": return Qt.resolvedUrl("pages/CrimsonGlassPage.qml")
                    case "login-manager": return Qt.resolvedUrl("pages/LoginManagerPage.qml")
                    case "network": return Qt.resolvedUrl("pages/NetworkPage.qml")
                    case "bluetooth": return Qt.resolvedUrl("pages/BluetoothPage.qml")
                    case "apps": return Qt.resolvedUrl("pages/AppsPage.qml")
                    case "accounts": return Qt.resolvedUrl("pages/AccountsPage.qml")
                    case "datetime": return Qt.resolvedUrl("pages/DateTimePage.qml")
                    case "privacy": return Qt.resolvedUrl("pages/PrivacyPage.qml")
                    case "power": return Qt.resolvedUrl("pages/PowerPage.qml")
                    case "accessibility": return Qt.resolvedUrl("pages/AccessibilityPage.qml")
                    case "updates": return Qt.resolvedUrl("pages/UpdatesPage.qml")
                    case "display": return Qt.resolvedUrl("pages/DisplayPage.qml")
                    case "sound": return Qt.resolvedUrl("pages/SoundPage.qml")
                    case "notifications": return Qt.resolvedUrl("pages/NotificationsPage.qml")
                    case "storage": return Qt.resolvedUrl("pages/StoragePage.qml")
                    case "gaming": return Qt.resolvedUrl("pages/GamingPage.qml")
                    case "iot": return Qt.resolvedUrl("pages/IoTPage.qml")
                    default: return Qt.resolvedUrl("pages/SystemPage.qml")
                    }
                }
            }
        }
    }

    // Atajos: Ctrl+F busca, Alt+← o el botón «atrás» del ratón vuelven.
    Shortcut {
        sequence: StandardKey.Find
        onActivated: {
            if (!window.compact)
                searchField.focusInput()
        }
    }
    Shortcut {
        sequences: [StandardKey.Back, "Alt+Left"]
        onActivated: window.back()
    }
    MouseArea {
        anchors.fill: parent
        z: -2
        acceptedButtons: Qt.BackButton
        onClicked: window.back()
    }

    Toast {
        id: globalToast
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 96
        Component.onCompleted: System.actionFailed.connect(function (msg) { globalToast.show(msg) })
    }
}
