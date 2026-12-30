import QtQuick
import org.kde.plasma.components as PlasmaComponents3

Item {
    id: trash

    required property Item dockRow
    required property bool crimson
    signal openRequested()

    width: dockRow.slotWidth
    height: dockRow.height
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Papelera"
    Accessible.onPressAction: openRequested()
    Keys.onReturnPressed: openRequested()
    Keys.onSpacePressed: openRequested()

    DockIcon {
        source: "user-trash"
        dockRow: trash.dockRow
        crimson: trash.crimson
        pressed: mouseArea.pressed
        focused: trash.activeFocus
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: dockRow.iconBottomMargin
    }

    PlasmaComponents3.ToolTip {
        visible: mouseArea.containsMouse
        delay: 500
        text: trash.Accessible.name
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: trash.openRequested()
    }
}
