import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.taskmanager as TaskManager
import "DockMotion.js" as Motion

PlasmoidItem {
    id: root

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    compactRepresentation: dockContent
    fullRepresentation: dockContent
    toolTipMainText: ""
    toolTipSubText: ""

    Layout.fillWidth: false
    Layout.fillHeight: false

    readonly property bool dark: PlasmaCore.Theme.textColor.hsvValue > 0.5
    readonly property bool crimson: Plasmoid.configuration.profile === "crimson"
    readonly property bool inPanel: Plasmoid.location === PlasmaCore.Types.BottomEdge
        || Plasmoid.location === PlasmaCore.Types.TopEdge
    readonly property bool motionEnabled: Kirigami.Units.longDuration > 0

    // Tamaños de la referencia (1920x1080) a escala de la pantalla, como la
    // altura del panel que fija el layout de DylanOS.
    readonly property real escala: Screen.width > 0 && Screen.height > 0
        ? Math.max(0.4, Math.min(2, Math.min(Screen.width / 1920, Screen.height / 1080))) : 1
    readonly property int configuredIconSize: Math.round((Plasmoid.configuration.iconSize !== 48
        ? Plasmoid.configuration.iconSize : 48 * Plasmoid.configuration.zoomPercent / 100) * escala)
    readonly property int configuredHoverSize: Math.max(configuredIconSize,
        Math.round(Plasmoid.configuration.hoverSize * escala))
    readonly property int itemCount: tasksModel.count + 1
    readonly property int spacing: Math.round(Plasmoid.configuration.iconSpacing * escala)
    readonly property int padding: Math.round(Plasmoid.configuration.dockPadding * escala)
    readonly property int separatorWidth: Math.round(20 * escala)
    readonly property real cellWidth: Motion.slotWidth(configuredIconSize, configuredHoverSize)
    readonly property real naturalWidth: itemCount * cellWidth + (itemCount + 1) * spacing
        + separatorWidth + 2 * padding
    readonly property real fit: Screen.width > 0 ? Math.min(1, Math.max(1, Screen.width - 32) / naturalWidth) : 1
    readonly property int iconBottomMargin: Math.round((root.inPanel ? 10 : 16) * escala)
    readonly property int reflectHeight: Plasmoid.configuration.showReflection ? 10 : 0

    Layout.minimumWidth: Math.ceil(naturalWidth * fit)
    Layout.preferredWidth: Layout.minimumWidth
    Layout.maximumWidth: Layout.minimumWidth
    Layout.minimumHeight: Math.ceil(configuredHoverSize * fit) + root.iconBottomMargin + reflectHeight
    Layout.preferredHeight: Layout.minimumHeight

    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.ActivityInfo { id: activities }

    P5Support.DataSource {
        id: explorerLauncher
        engine: "executable"
        onNewData: (command) => disconnectSource(command)
    }

    TaskManager.TasksModel {
        id: tasksModel

        sortMode: TaskManager.TasksModel.SortManual
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        groupingWindowTasksThreshold: -1
        launchInPlace: true
        hideActivatedLaunchers: true
        virtualDesktop: desktops.currentDesktop
        filterByVirtualDesktop: true
        activity: activities.currentActivity
        filterByActivity: true

        property bool launchersReady: false
        onLauncherListChanged: {
            if (launchersReady)
                Plasmoid.configuration.launchers = launcherList
        }
        Component.onCompleted: {
            // Microsoft cambió el ID de su paquete oficial; migra únicamente
            // ese pin antiguo sin alterar la selección ni el orden del usuario.
            const pins = Plasmoid.configuration.launchers;
            let migrated = [];
            for (let i = 0; i < pins.length; ++i) {
                const pin = String(pins[i]) === "applications:code.desktop"
                    ? "applications:com.microsoft.VSCode.desktop" : pins[i];
                if (migrated.indexOf(pin) < 0)
                    migrated.push(pin);
            }
            launcherList = migrated;
            launchersReady = true;
            Plasmoid.configuration.launchers = launcherList;
        }
    }

    // Popup de ventanas del grupo (port del window grouping de Plank):
    // una placa de vidrio con la lista de ventanas de la app.
    WindowListPopup {
        id: groupPopup
        taskModelRef: tasksModel
    }

    function toggleApp(index, anchor) {
        const task = tasksModel.makeModelIndex(index)
        if (tasksModel.data(task, TaskManager.AbstractTasksModel.IsGroupParent)) {
            const count = tasksModel.data(task, TaskManager.AbstractTasksModel.ChildCount)
            for (let child = 0; child < count; ++child) {
                const windowIndex = tasksModel.makeModelIndex(index, child)
                if (tasksModel.data(windowIndex, TaskManager.AbstractTasksModel.IsActive)) {
                    tasksModel.requestActivate(tasksModel.makeModelIndex(index, (child + 1) % count))
                    return
                }
            }
            groupPopup.openFor(index, anchor, root)
        } else if (tasksModel.data(task, TaskManager.AbstractTasksModel.IsWindow)
                   && tasksModel.data(task, TaskManager.AbstractTasksModel.IsActive)) {
            tasksModel.requestToggleMinimized(task)
        } else {
            tasksModel.requestActivate(task)
        }
    }

    // Activa una ventana concreta de un grupo (desde el menú contextual o
    // el popup de ventanas).
    function activateWindow(index, childPosition) {
        tasksModel.requestActivate(tasksModel.makeModelIndex(index, childPosition));
        groupPopup.close();
    }

    Component {
        id: dockContent

        Item {
            implicitWidth: root.Layout.minimumWidth
            implicitHeight: root.Layout.minimumHeight
            DockSurface {
                // El panel de Plasma ya tiene vidrio nativo y máscara KWin.
                // Dibujar la placa QML encima crearía un segundo contorno.
                visible: !root.inPanel
                anchors.fill: parent
                radius: Plasmoid.configuration.cornerRadius
                dark: root.dark
                crimson: root.crimson
                nativePanel: root.inPanel
                backgroundOpacity: Plasmoid.configuration.backgroundOpacity
                accent: Plasmoid.configuration.accentColor
            }

            DockTrack {
                id: iconRow
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.reflectHeight
                height: parent.height - root.reflectHeight
                spacing: root.spacing * root.fit
                iconSize: root.configuredIconSize * root.fit
                hoverSize: root.configuredHoverSize * root.fit
                slotWidth: root.cellWidth * root.fit
                motionEnabled: root.motionEnabled
                iconBottomMargin: root.iconBottomMargin

                Repeater {
                    model: tasksModel

                    delegate: DockItemDelegate {
                        id: taskDelegate

                        required property int index
                        required property var model

                        dockRow: iconRow
                        delegateIndex: index
                        appIcon: model.decoration
                        appName: model.display !== undefined ? model.display : ""
                        isRunning: model.IsWindow === true || model.IsGroupParent === true
                        isPinned: model.IsLauncher === true || model.HasLauncher === true
                        windowCount: model.ChildCount !== undefined ? model.ChildCount : 0
                        demandingAttention: model.IsDemandingAttention === true
                        dockRootItem: root
                        taskModelRef: tasksModel

                        onAppClicked: root.toggleApp(index, taskDelegate)
                        onNewWindowRequested: tasksModel.requestNewInstance(tasksModel.makeModelIndex(index))

                        onWheelMoved: (wheel) => {
                            const baseIndex = tasksModel.makeModelIndex(index)
                            const childCount = tasksModel.data(baseIndex, TaskManager.AbstractTasksModel.ChildCount) || 0
                            if (childCount < 2) {
                                wheel.accepted = false
                                return
                            }
                            let activeChild = -1
                            for (let i = 0; i < childCount; ++i) {
                                if (tasksModel.data(tasksModel.makeModelIndex(index, i), TaskManager.AbstractTasksModel.IsActive)) {
                                    activeChild = i
                                    break
                                }
                            }
                            const step = wheel.angleDelta.y < 0 ? 1 : -1
                            let target
                            if (activeChild < 0) {
                                target = step > 0 ? 0 : childCount - 1
                            } else {
                                target = (activeChild + step + childCount) % childCount
                            }
                            tasksModel.requestActivate(tasksModel.makeModelIndex(index, target))
                        }

                        onTogglePin: {
                            var idx = tasksModel.makeModelIndex(index)
                            var url = tasksModel.data(idx, TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon)
                            if (isPinned) {
                                tasksModel.requestRemoveLauncher(url)
                            } else {
                                tasksModel.requestAddLauncher(url)
                            }
                        }
                    }
                }

                Item {
                    width: root.separatorWidth * root.fit
                    height: iconRow.height

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: iconRow.iconBottomMargin + 4
                        width: 1
                        height: iconRow.iconSize * 0.86
                        radius: 0.5
                        color: root.dark ? "#70FFFFFF" : "#550A0A0A"
                    }
                }

                DockTrashItem {
                    dockRow: iconRow
                    crimson: root.crimson
                    onOpenRequested: explorerLauncher.connectSource("dylanos-explorer --path trash:/")
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 3
                width: Math.max(0, iconRow.width * 0.9)
                height: root.reflectHeight
                radius: Math.min(6, root.reflectHeight / 2)
                gradient: Gradient {
                    GradientStop { position: 0; color: root.dark ? "#2AFFFFFF" : "#26DC143C" }
                    GradientStop { position: 1; color: "transparent" }
                }
                visible: root.reflectHeight > 0 && iconRow.width > 0
            }
        }
    }
}
