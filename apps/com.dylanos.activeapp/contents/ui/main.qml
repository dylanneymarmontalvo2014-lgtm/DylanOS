pragma ComponentBehavior: Bound
import QtQuick
import org.kde.plasma.core as PlasmaCore
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager
import org.kde.plasma.plasma5support as P5Support
import "ActiveAppLogic.js" as ActiveAppLogic

PlasmoidItem {
    id: root

    property string activeAppName: "DylanOS"
    property string activeAppId: ""
    property int activeIndex: -1
    property bool hasActiveTask: false
    property bool canMinimize: false
    property bool canMaximize: false
    property bool canClose: false
    property bool isMaximized: false
    property bool isKeepAbove: false
    property real requestedWidth: 120

    P5Support.DataSource {
        id: shortcutRunner
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => disconnectSource(sourceName)
    }

    function openBrowserPage(page) {
        var browser = root.activeAppId === "org.dylanos.browser" ? "dylanos-browser"
                    : root.activeAppId === "firefox-esr" ? "firefox-esr" : "firefox"
        if (["about:preferences", "about:downloads", "about:addons", "about:config"].indexOf(page) >= 0)
            shortcutRunner.connectSource(browser + " --new-tab " + page)
    }

    readonly property bool isGeckoBrowser: activeAppId === "org.dylanos.browser"
        || activeAppId.toLowerCase().indexOf("firefox") >= 0
    readonly property bool isConfiguration: activeAppId === "org.dylanos.configuration"
    readonly property bool isExplorer: activeAppId === "org.dylanos.explorer"

    TaskManager.TasksModel {
        id: tasksModel
        filterByScreen: false
        filterByVirtualDesktop: false
        filterNotMinimized: false
        groupMode: TaskManager.TasksModel.GroupDisabled
    }

    Connections {
        target: tasksModel
        function onDataChanged() { root.updateActiveApp() }
        function onRowsInserted() { root.updateActiveApp() }
        function onRowsRemoved() { root.updateActiveApp() }
        function onModelReset() { root.updateActiveApp() }
        function onCountChanged() { root.updateActiveApp() }
    }

    Component.onCompleted: root.updateActiveApp()

    Layout.fillWidth: false
    Layout.fillHeight: true
    Layout.minimumWidth: 120
    Layout.maximumWidth: 4096
    Layout.preferredWidth: Math.min(Math.max(root.requestedWidth, 120), 4096)

    compactRepresentation: activeAppContent
    fullRepresentation: activeAppContent

    Component {
        id: activeAppContent

        Item {
            id: container
            implicitWidth: Math.max(120, contentRow.implicitWidth + 16)
            implicitHeight: parent ? parent.height : 42
            onImplicitWidthChanged: root.requestedWidth = implicitWidth
            Component.onCompleted: root.requestedWidth = implicitWidth

            RowLayout {
                id: contentRow
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 5
                anchors.rightMargin: 8
                spacing: 10

                Text {
                    id: titleLabel
                    text: root.activeAppName
                    font.bold: true
                    font.pixelSize: 13
                    font.family: "Inter"
                    color: PlasmaCore.Theme.textColor
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    Layout.fillWidth: false
                    Layout.minimumWidth: implicitWidth
                    Layout.alignment: Qt.AlignVCenter
                }

                QQC2.ToolButton {
                    id: shortcutsButton
                    text: "Atajos"
                    font.pixelSize: 13
                    font.family: "Inter"
                    Accessible.name: "Atajos de la aplicación activa"
                    Layout.preferredHeight: 22
                    Layout.alignment: Qt.AlignVCenter
                    topPadding: 0
                    bottomPadding: 0
                    leftPadding: 6
                    rightPadding: 6
                    onClicked: shortcutsMenu.open()

                    background: Rectangle {
                        radius: 6
                        color: shortcutsButton.down ? "#9c0b28"
                            : shortcutsButton.hovered ? "#332f2026" : "transparent"
                    }

                    // El estilo de Qt puede añadir padding asimétrico al ToolButton.
                    // Centrar las etiquetas en su área de contenido de 22 px.
                    contentItem: Item {
                        implicitWidth: labels.implicitWidth
                        implicitHeight: labels.implicitHeight

                        Row {
                            id: labels
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5

                            Text {
                                id: shortcutsLabel
                                text: "Atajos"
                                anchors.verticalCenter: parent.verticalCenter
                                color: PlasmaCore.Theme.textColor
                                font.pixelSize: 13
                                font.family: "Inter"
                            }
                            Text {
                                text: "⌄"
                                anchors.verticalCenter: parent.verticalCenter
                                color: PlasmaCore.Theme.disabledTextColor
                                font.pixelSize: 13
                                font.family: "Inter"
                            }
                        }
                    }

                    QQC2.Menu {
                        id: shortcutsMenu
                        y: shortcutsButton.height

                        QQC2.MenuItem {
                            text: "Configuración del navegador"
                            visible: root.isGeckoBrowser
                            onTriggered: root.openBrowserPage("about:preferences")
                        }
                        QQC2.MenuItem {
                            text: "Descargas"
                            visible: root.isGeckoBrowser
                            onTriggered: root.openBrowserPage("about:downloads")
                        }
                        QQC2.MenuItem {
                            text: "Complementos"
                            visible: root.isGeckoBrowser
                            onTriggered: root.openBrowserPage("about:addons")
                        }
                        QQC2.MenuItem {
                            text: "Configuración avanzada"
                            visible: root.isGeckoBrowser
                            onTriggered: root.openBrowserPage("about:config")
                        }
                        QQC2.MenuItem {
                            text: "Red e Internet"
                            visible: root.isConfiguration
                            onTriggered: shortcutRunner.connectSource("dylanos-configuration --page network")
                        }
                        QQC2.MenuItem {
                            text: "Personalización"
                            visible: root.isConfiguration
                            onTriggered: shortcutRunner.connectSource("dylanos-configuration --page personalization")
                        }
                        QQC2.MenuItem {
                            text: "Pantalla"
                            visible: root.isConfiguration
                            onTriggered: shortcutRunner.connectSource("dylanos-configuration --page display")
                        }
                        QQC2.MenuItem {
                            text: "Sonido"
                            visible: root.isConfiguration
                            onTriggered: shortcutRunner.connectSource("dylanos-configuration --page sound")
                        }
                        QQC2.MenuItem {
                            text: "Carpeta personal"
                            visible: root.isExplorer
                            onTriggered: shortcutRunner.connectSource("dylanos-explorer")
                        }
                        QQC2.MenuItem {
                            text: "Papelera"
                            visible: root.isExplorer
                            onTriggered: shortcutRunner.connectSource("dylanos-explorer --path trash:/")
                        }
                        QQC2.MenuSeparator { visible: (root.isGeckoBrowser || root.isConfiguration || root.isExplorer) && root.hasActiveTask }
                        QQC2.MenuItem {
                            text: "Configuración de DylanOS"
                            visible: !root.hasActiveTask
                            onTriggered: shortcutRunner.connectSource("dylanos-configuration")
                        }
                        QQC2.MenuItem {
                            text: "Archivos"
                            visible: !root.hasActiveTask
                            onTriggered: shortcutRunner.connectSource("dylanos-explorer")
                        }
                        QQC2.MenuItem {
                            text: "Nueva ventana"
                            visible: root.hasActiveTask
                            onTriggered: root.actionNewInstance()
                        }
                        QQC2.MenuItem {
                            text: "Minimizar"
                            visible: root.hasActiveTask
                            enabled: root.canMinimize
                            onTriggered: root.actionMinimize()
                        }
                        QQC2.MenuItem {
                            text: root.isMaximized ? "Restaurar tamaño" : "Maximizar"
                            visible: root.hasActiveTask
                            enabled: root.canMaximize
                            onTriggered: root.actionMaximize()
                        }
                        QQC2.MenuItem {
                            text: root.isKeepAbove ? "Desactivar siempre visible" : "Mantener siempre encima"
                            visible: root.hasActiveTask
                            onTriggered: root.actionKeepAbove()
                        }
                        QQC2.MenuItem {
                            text: "Cerrar ventana"
                            visible: root.hasActiveTask
                            enabled: root.canClose
                            onTriggered: root.actionClose()
                        }
                    }
                }
            }
        }
    }

    function resolveAppName(idx) {
        var appName = ActiveAppLogic.humanName(tasksModel.data(idx, TaskManager.AbstractTasksModel.AppName))
        if (appName) return appName

        var genericName = ActiveAppLogic.humanName(tasksModel.data(idx, TaskManager.AbstractTasksModel.GenericName))
        if (genericName) return genericName

        var appId = ActiveAppLogic.nameFromId(tasksModel.data(idx, TaskManager.AbstractTasksModel.AppId))
        if (appId) return appId

        var display = ActiveAppLogic.nameFromDisplay(tasksModel.data(idx, Qt.DisplayRole))
        if (display) return display

        return "Aplicación"
    }

    function updateActiveApp() {
        var found = false
        for (var i = 0; i < tasksModel.count; ++i) {
            var idx = tasksModel.makeModelIndex(i)
            if (tasksModel.data(idx, TaskManager.AbstractTasksModel.IsActive) === true) {
                root.activeIndex = i
                root.hasActiveTask = true
                root.activeAppName = resolveAppName(idx)
                root.activeAppId = String(tasksModel.data(idx, TaskManager.AbstractTasksModel.AppId) || "").replace(/\.desktop$/, "")
                root.canMinimize = tasksModel.data(idx, TaskManager.AbstractTasksModel.IsMinimizable) === true
                root.canMaximize = tasksModel.data(idx, TaskManager.AbstractTasksModel.IsMaximizable) === true
                root.canClose = tasksModel.data(idx, TaskManager.AbstractTasksModel.IsClosable) === true
                root.isMaximized = tasksModel.data(idx, TaskManager.AbstractTasksModel.IsMaximized) === true
                root.isKeepAbove = tasksModel.data(idx, TaskManager.AbstractTasksModel.IsKeepAbove) === true
                found = true
                break
            }
        }
        if (!found) {
            root.activeIndex = -1
            root.hasActiveTask = false
            root.activeAppName = "DylanOS"
            root.activeAppId = ""
            root.canMinimize = false
            root.canMaximize = false
            root.canClose = false
            root.isMaximized = false
            root.isKeepAbove = false
        }
    }

    function actionMinimize() {
        if (root.activeIndex >= 0) {
            tasksModel.requestToggleMinimized(tasksModel.makeModelIndex(root.activeIndex))
        }
    }

    function actionNewInstance() {
        if (root.activeIndex >= 0) {
            tasksModel.requestNewInstance(tasksModel.makeModelIndex(root.activeIndex))
        }
    }

    function actionMaximize() {
        if (root.activeIndex >= 0) {
            tasksModel.requestToggleMaximized(tasksModel.makeModelIndex(root.activeIndex))
        }
    }

    function actionClose() {
        if (root.activeIndex >= 0) {
            tasksModel.requestClose(tasksModel.makeModelIndex(root.activeIndex))
        }
    }

    function actionKeepAbove() {
        if (root.activeIndex >= 0) {
            tasksModel.requestToggleKeepAbove(tasksModel.makeModelIndex(root.activeIndex))
        }
    }
}
