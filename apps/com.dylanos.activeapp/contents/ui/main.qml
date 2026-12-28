pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import org.kde.plasma.core as PlasmaCore
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager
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
    // Tamaño de la referencia (1920x1080) a escala de la pantalla detectada.
    readonly property real escala: Screen.width > 0 && Screen.height > 0
        ? Math.max(0.4, Math.min(2, Math.min(Screen.width / 1920, Screen.height / 1080))) : 1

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
                    font.pixelSize: Math.max(10, Math.round(13 * root.escala))
                    font.family: "Inter"
                    color: PlasmaCore.Theme.textColor
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    Layout.fillWidth: false
                    Layout.minimumWidth: implicitWidth
                    Layout.alignment: Qt.AlignVCenter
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
