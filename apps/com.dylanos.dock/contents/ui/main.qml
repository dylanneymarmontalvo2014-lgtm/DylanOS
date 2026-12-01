import QtQuick
import QtQuick.Layouts
import QtQml.Models
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    compactRepresentation: dockContent
    fullRepresentation: dockContent

    // Nunca estirar: el dock mide exactamente lo que ocupan sus iconos.
    Layout.fillWidth: false
    Layout.fillHeight: false

    readonly property bool dark: PlasmaCore.Theme.textColor.hsvValue > 0.5

    // Perfil visual del dock. "bigSur" es el perfil Big Sur dark (vidrio
    // carbón con reflejo especular); "crimson" conserva el acabado Crimson
    // Glass de la 0.5. Los perfiles no cambian el comportamiento, solo la
    // superficie.
    readonly property bool bigSurProfile: Plasmoid.configuration.profile !== "crimson"

    // Escala de iconos en porcentaje sobre la base de 48 px del tema.
    // zoomPercent 145 => icono base 70 px (48 * 1.45, redondeado).
    readonly property int computedIconSize: Math.round(48 * Plasmoid.configuration.zoomPercent / 100)

    // Si el usuario fija un tamaño manual (distinto de la base calculada),
    // se respeta; zoomPercent manda cuando iconSize quedó en el defecto 48.
    readonly property int effectiveIconSize: Plasmoid.configuration.iconSize !== 48
        ? Plasmoid.configuration.iconSize : computedIconSize

    readonly property int effectiveIconExtent: Math.max(effectiveIconSize,
                                                        Plasmoid.configuration.hoverSize)
    readonly property int dockRowWidth: Math.max(1, tasksModel.count) * (effectiveIconExtent + 8)
        + Math.max(0, tasksModel.count - 1) * Plasmoid.configuration.iconSpacing

    // Port del reflect de Plank: franja espejada bajo los iconos. Ocupa una
    // fracción del tamaño base, por eso se reserva en el alto del applet.
    readonly property bool reflectEnabled: Plasmoid.configuration.showReflection
    readonly property int reflectHeight: reflectEnabled ? Math.max(10, Math.round(effectiveIconSize * 0.28)) : 0

    Layout.minimumWidth: dockRowWidth + (Plasmoid.configuration.dockPadding * 2)
    Layout.maximumWidth: Layout.minimumWidth
    Layout.preferredWidth: Layout.minimumWidth
    Layout.minimumHeight: effectiveIconExtent + 18 + reflectHeight
    Layout.preferredHeight: Layout.minimumHeight

    Behavior on Layout.minimumWidth {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    // Salvaguarda del ocultamiento inteligente: el modo activo vive en el
    // panel (dock.hiding = "dodgewindows", se esconde salvo que una ventana
    // lo necesite) y lo aplica el layout de DylanOS. Este applet no puede
    // reescribir la política de su contenedor; cuando intelligentHide está
    // activado solo documenta el contrato y las preferencias quedan listas
    // para el panel. Es la parte conmutable del port de hide de Plank.
    readonly property bool intelligentHideActive: Plasmoid.configuration.intelligentHide

    TaskManager.TasksModel {
        id: tasksModel

        // Port del modelo de Plank: una entrada por aplicación. Las ventanas
        // de la misma app viven como hijas del grupo y se listan en el popup.
        sortMode: TaskManager.TasksModel.SortManual
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        filterByVirtualDesktop: true
        filterByScreen: false
        filterNotMinimized: false

        // Apps fijadas por defecto. Todos los IDs existen en el ISO:
        // el navegador oficial es org.dylanos.browser (firefox-esr no se envía).
        launcherList: [
            "applications:org.dylanos.explorer.desktop",
            "applications:org.dylanos.browser.desktop",
            "applications:com.microsoft.VSCode.desktop",
            "applications:dylanos-app-center.desktop",
            "applications:org.dylanos.store.desktop",
            "applications:org.dylanos.configuration.desktop",
            "applications:org.dylanos.calculator.desktop"
        ]

        onLauncherListChanged: {
            Plasmoid.configuration.launchers = launcherList;
        }

        Component.onCompleted: {
            launcherList = Plasmoid.configuration.launchers;
        }
    }

    // Popup de ventanas del grupo (port del window grouping de Plank):
    // una placa de vidrio con la lista de ventanas de la app.
    WindowListPopup {
        id: groupPopup
        taskModelRef: tasksModel
    }

    // Fila de iconos del dock; la fija dockContent al completarse para que
    // las funciones del applet puedan anclar popups a un icono concreto.
    property Item dockRowRef

    function toggleApp(index) {
        const baseIndex = tasksModel.makeModelIndex(index);
        const isWindow = tasksModel.data(baseIndex, TaskManager.AbstractTasksModel.IsWindow) === true;
        if (!isWindow) {
            tasksModel.requestActivate(baseIndex);
            return;
        }
        const childCount = tasksModel.data(baseIndex, TaskManager.AbstractTasksModel.ChildCount) || 0;
        if (childCount < 2) {
            // Ventana única: click = enfocar; si ya está enfocada, minimizar.
            if (tasksModel.activeTask === baseIndex) {
                tasksModel.requestToggleMinimized(baseIndex);
            } else {
                tasksModel.requestActivate(baseIndex);
            }
            return;
        }
        // Grupo multi-ventana: cicla el foco; si ninguna ventana tiene el
        // foco, abre el popup con la lista para elegirla.
        let activeChild = -1;
        for (let i = 0; i < childCount; ++i) {
            if (tasksModel.makeModelIndex(index, i) === tasksModel.activeTask) {
                activeChild = i;
                break;
            }
        }
        if (activeChild >= 0) {
            tasksModel.requestActivate(tasksModel.makeModelIndex(index, (activeChild + 1) % childCount));
            return;
        }
        const anchor = dockRowRef && dockRowRef.children[index] ? dockRowRef.children[index] : null;
        groupPopup.openFor(index, anchor, root);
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
            Component.onCompleted: root.dockRowRef = dockRow

            Rectangle {
                id: dockBackground
                anchors.fill: parent
                radius: Plasmoid.configuration.cornerRadius
                // Dark-mode tokens remain color: "#0a080b" and border.color: "#66f4dce5".
                color: root.dark ? "#0a080b" : "#fbf8f8"
                antialiasing: true
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: root.bigSurProfile
                            ? Qt.rgba(24 / 255, 24 / 255, 28 / 255,
                                Math.min(0.78, Plasmoid.configuration.backgroundOpacity + 0.16))
                            : Qt.rgba(root.dark ? 68 / 255 : 1, root.dark ? 28 / 255 : 1, root.dark ? 42 / 255 : 1,
                                Math.min(0.76, Plasmoid.configuration.backgroundOpacity + 0.18))
                    }
                    GradientStop {
                        position: 0.42
                        color: root.bigSurProfile
                            ? Qt.rgba(16 / 255, 16 / 255, 20 / 255,
                                Math.min(0.90, Plasmoid.configuration.backgroundOpacity + 0.26))
                            : Qt.rgba(root.dark ? 24 / 255 : 248 / 255, root.dark ? 18 / 255 : 246 / 255, root.dark ? 25 / 255 : 246 / 255,
                                Math.min(0.92, Plasmoid.configuration.backgroundOpacity + 0.27))
                    }
                    GradientStop {
                        position: 1
                        color: root.bigSurProfile
                            ? Qt.rgba(6 / 255, 6 / 255, 8 / 255,
                                Math.min(0.92, Plasmoid.configuration.backgroundOpacity + 0.28))
                            : Qt.rgba(root.dark ? 8 / 255 : 240 / 255, root.dark ? 8 / 255 : 236 / 255, root.dark ? 11 / 255 : 236 / 255,
                                Math.min(0.94, Plasmoid.configuration.backgroundOpacity + 0.30))
                    }
                }

                Behavior on radius { NumberAnimation { duration: 150 } }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    border.color: root.bigSurProfile
                        ? (root.dark ? "#59ffffff" : "#3381172c")
                        : (root.dark ? "#66f4dce5" : "#3381172c")
                    border.width: 1
                }

                // Reflejo de cristal en la parte alta: se dibuja con gradiente,
                // sin blur por software ni efectos costosos por fotograma.
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 1
                    height: Math.max(0, parent.height * 0.62)
                    radius: Math.max(0, parent.radius - 1)
                    clip: true
                    gradient: Gradient {
                        GradientStop { position: 0; color: root.dark ? "#20ffffff" : "#22000000" }
                        GradientStop { position: 0.42; color: root.dark ? "#0affd9e3" : "#10000000" }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }

                // Línea especular carmesí: da profundidad sin animar blur ni
                // sombras costosas durante la ampliación de los iconos.
                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: 1
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(0, parent.width - parent.radius * 1.5)
                    height: 1
                    radius: 1
                    color: "#ff5274"
                    opacity: root.bigSurProfile ? 0.30 : 0.48
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 1
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(0, parent.width - parent.radius * 1.5)
                    height: 1
                    radius: 1
                    color: "#dc143c"
                    opacity: root.bigSurProfile ? 0.12 : 0.18
                }
            }

            Row {
                id: dockRow
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: 9
                spacing: Plasmoid.configuration.iconSpacing
                property int hoverIndex: -1

                Repeater {
                    model: tasksModel

                    delegate: DockItemDelegate {
                        dockRoot: dockRow
                        delegateIndex: index
                        appIcon: model.decoration
                        appName: model.display !== undefined ? model.display : ""
                        isRunning: model.IsWindow === true
                        isPinned: model.IsLauncher === true
                        windowCount: model.ChildCount !== undefined ? model.ChildCount : 0
                        demandingAttention: model.IsDemandingAttention === true
                        groupPopup: root.groupPopup
                        dockRootItem: root
                        taskModelRef: tasksModel

                        onAppClicked: root.toggleApp(index)

                        onWheelMoved: (wheel) => {
                            const baseIndex = tasksModel.makeModelIndex(index)
                            const childCount = tasksModel.data(baseIndex, TaskManager.AbstractTasksModel.ChildCount) || 0
                            if (childCount < 2) {
                                return
                            }
                            const active = tasksModel.activeTask
                            let activeChild = -1
                            for (let i = 0; i < childCount; ++i) {
                                if (tasksModel.makeModelIndex(index, i) === active) {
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
            }

            // Reflect estilo dock Big Sur: eco espejado del icono bajo el
            // puntero, dibujado con un degradado vertical (sin capas ni
            // ShaderEffect por fotograma).
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 3
                width: Math.max(0, dockRow.width * 0.9)
                height: root.reflectHeight
                radius: Math.min(6, root.reflectHeight / 2)
                gradient: Gradient {
                    GradientStop { position: 0; color: root.bigSurProfile ? "#26ffffff" : "#26dc143c" }
                    GradientStop { position: 1; color: "transparent" }
                }
                visible: root.reflectEnabled && dockRow.width > 0
            }
        }
    }
}
