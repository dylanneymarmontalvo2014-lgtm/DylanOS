import QtQuick
import org.kde.plasma.core as PlasmaCore
import QtQuick.Controls as QQC2
import QtQuick.Controls.Basic as DockControls
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.taskmanager as TaskManager

Item {
    id: delegateRoot

    property var appIcon
    required property Item dockRow
    property var dockRootItem
    // Referencia al TasksModel del applet (una sola instancia para todo el
    // dock); los delegados nunca crean modelos propios.
    property var taskModelRef
    property int delegateIndex: -1
    property string appName: ""
    property bool isRunning: false
    property bool isPinned: false
    property int windowCount: 0
    property bool demandingAttention: false

    signal appClicked()
    signal wheelMoved(variant wheel)
    signal togglePin()
    signal newWindowRequested()

    width: dockRow.slotWidth
    height: dockRow.height
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: appName
    Accessible.onPressAction: appClicked()
    Keys.onReturnPressed: appClicked()
    Keys.onSpacePressed: appClicked()
    Keys.onMenuPressed: contextMenu.popup()

    DockIcon {
        source: delegateRoot.appIcon
        dockRow: delegateRoot.dockRow
        crimson: delegateRoot.dockRootItem.crimson
        pressed: mouseArea.pressed
        focused: delegateRoot.activeFocus
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: dockRow.iconBottomMargin
    }

    // Conteo de ventanas opcional: número junto al icono cuando la app
    // tiene más de una ventana.
    Rectangle {
        id: countBadge
        visible: delegateRoot.isRunning && delegateRoot.windowCount > 1
            && Plasmoid.configuration.showWindowCount
        width: Math.max(18, countText.implicitWidth + 8)
        height: 18
        radius: 9
        color: "#B3000000"
        border.color: Qt.rgba(1, 1, 1, 0.18)
        border.width: 1
        antialiasing: true
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.right
        anchors.leftMargin: -4

        PlasmaComponents3.Label {
            id: countText
            anchors.centerIn: parent
            text: delegateRoot.windowCount
            font.pointSize: 8
            font.weight: Font.Bold
            color: "#ffffff"
        }
    }

    // Indicadores seleccionables: "running" rayitas por ventana, "dot"
    // rayita del tema, "squircle" pastilla grande; con showIndicator en
    // falso no se dibuja nada.
    Rectangle {
        id: indicator
        width: (delegateRoot.isRunning && Plasmoid.configuration.showIndicator
                && Plasmoid.configuration.indicatorMode !== "null")
            ? (Plasmoid.configuration.indicatorMode === "running"
                ? Math.min(34, 4 + Math.max(1, delegateRoot.windowCount) * 5)
                : Plasmoid.configuration.indicatorMode === "squircle" ? 7 : 12)
            : 0
        height: Plasmoid.configuration.indicatorMode === "squircle" ? 7 : 4
        radius: Plasmoid.configuration.indicatorMode === "squircle" ? 3.5 : 2
        gradient: Plasmoid.configuration.indicatorMode === "squircle" || delegateRoot.demandingAttention
            ? null : plainGradient
        color: delegateRoot.demandingAttention ? "#FFB2C2" : Plasmoid.configuration.accentColor
        opacity: width > 0 ? 1 : 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2

        Gradient {
            id: plainGradient
            GradientStop { position: 0; color: "#ff718b" }
            GradientStop { position: 1; color: Plasmoid.configuration.accentColor }
        }

        Behavior on width { NumberAnimation { duration: 140 } }
        Behavior on opacity { NumberAnimation { duration: 140 } }
    }

    PlasmaComponents3.ToolTip {
        visible: mouseArea.containsMouse && delegateRoot.appName !== ""
        delay: 500
        text: delegateRoot.appName
    }

    component DockMenuItem: DockControls.MenuItem {
        id: menuEntry

        implicitWidth: Math.max(200, contentItem.implicitWidth + leftPadding + rightPadding)
        implicitHeight: Math.max(40, contentItem.implicitHeight + topPadding + bottomPadding)
        leftPadding: 16
        rightPadding: 16
        topPadding: 10
        bottomPadding: 10
        leftInset: 0
        rightInset: 0
        topInset: 0
        bottomInset: 0
        hoverEnabled: true
        indicator: null
        arrow: null

        contentItem: Text {
            text: menuEntry.text
            font: menuEntry.font
            color: menuEntry.enabled ? PlasmaCore.Theme.textColor : PlasmaCore.Theme.disabledTextColor
            textFormat: Text.PlainText
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignLeft
            elide: Text.ElideRight
        }

        background: Rectangle {
            radius: 14
            antialiasing: true
            border.width: 0
            color: {
                if (!menuEntry.enabled)
                    return "transparent"
                if (menuEntry.down)
                    return "#B01030"
                if (menuEntry.hovered || menuEntry.highlighted)
                    return "#DC143C"
                return "transparent"
            }
            Behavior on color {
                ColorAnimation { duration: 100; easing.type: Easing.OutCubic }
            }
        }
    }

    Component {
        id: windowEntryComponent

        DockMenuItem {
            required property int winIndex

            text: {
                const childIndex = contextMenu.windowChildIndex(winIndex);
                const title = childIndex ? contextMenu.childDisplayTitle(childIndex) : "";
                return title !== "" ? title : "Ventana " + (winIndex + 1);
            }

            onTriggered: {
                if (delegateRoot.dockRootItem) {
                    delegateRoot.dockRootItem.activateWindow(delegateRoot.delegateIndex, winIndex);
                }
                contextMenu.close();
            }
        }
    }

    DockControls.Menu {
        id: contextMenu
        padding: 8
        margins: 8
        spacing: 4
        leftInset: 0
        rightInset: 0
        topInset: 0
        bottomInset: 0
        implicitWidth: Math.max(216, implicitContentWidth + leftPadding + rightPadding)
        implicitHeight: implicitContentHeight + topPadding + bottomPadding
        modal: false
        dim: false
        focus: true
        closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside
        transformOrigin: Item.Center

        // popupType is available starting with Qt 6.8.
        Component.onCompleted: {
            if ("popupType" in contextMenu) {
                contextMenu["popupType"] = QQC2.Popup.Window
            }
        }

        onAboutToShow: rebuildWindowEntries()
        onClosed: clearWindowEntries()

        property var windowEntries: []

        function windowChildIndex(childPosition) {
            if (!delegateRoot.isRunning || !delegateRoot.taskModelRef) {
                return null;
            }
            return delegateRoot.taskModelRef.makeModelIndex(delegateRoot.delegateIndex, childPosition);
        }

        function childDisplayTitle(childIndex) {
            const title = delegateRoot.taskModelRef.data(childIndex, Qt.DisplayRole);
            return title !== undefined && title !== null ? String(title) : "";
        }

        function rebuildWindowEntries() {
            clearWindowEntries();
            if (!delegateRoot.isRunning || !delegateRoot.taskModelRef) {
                return;
            }
            const total = delegateRoot.taskModelRef.data(
                delegateRoot.taskModelRef.makeModelIndex(delegateRoot.delegateIndex),
                TaskManager.AbstractTasksModel.ChildCount) || 0;
            for (let i = 0; i < total; ++i) {
                const entry = windowEntryComponent.createObject(contextMenu, { "winIndex": i });
                if (entry) {
                    addItem(entry);
                    windowEntries.push(entry);
                }
            }
        }

        function clearWindowEntries() {
            while (windowEntries.length > 0) {
                const entry = windowEntries.pop();
                removeItem(entry);
                entry.destroy();
            }
        }

        background: Rectangle {
            radius: 22
            antialiasing: true
            border.width: 1
            border.color: PlasmaCore.Theme.textColor.hsvValue > 0.5 ? "#55f4dce5" : "#302a2b"
            gradient: Gradient {
                GradientStop { position: 0; color: PlasmaCore.Theme.textColor.hsvValue > 0.5 ? "#df25151f" : "#f8f4f4" }
                GradientStop { position: 1; color: PlasmaCore.Theme.textColor.hsvValue > 0.5 ? "#e609090c" : "#ebe6e6" }
            }
        }

        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 40
            height: 1
            radius: 1
            color: "#55ff718b"
        }

        contentItem: ListView {
            implicitWidth: contentItem.childrenRect.width
            implicitHeight: contentHeight
            model: contextMenu.contentModel
            currentIndex: contextMenu.currentIndex
            spacing: contextMenu.spacing
            clip: true
            interactive: false
            boundsBehavior: Flickable.StopAtBounds
        }

        delegate: DockMenuItem {}

        DockMenuItem {
            text: delegateRoot.isPinned ? "Quitar del Dock" : "Fijar en el Dock"
            onTriggered: delegateRoot.togglePin()
        }

        DockMenuItem {
            text: "Abrir una ventana nueva"
            visible: delegateRoot.isRunning
            onTriggered: delegateRoot.newWindowRequested()
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                contextMenu.popup()
            } else {
                delegateRoot.appClicked()
            }
        }
        onWheel: (wheel) => {
            delegateRoot.wheelMoved(wheel)
        }
    }
}
