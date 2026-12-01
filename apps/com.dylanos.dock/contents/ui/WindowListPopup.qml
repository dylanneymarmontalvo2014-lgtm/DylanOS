import QtQuick
import QtQuick.Layouts
import QtQml.Models
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// Popup de ventanas del grupo (port del window grouping de Plank): placa
// flotante anclada al icono que lista las ventanas de la app; click para
// activar la ventana elegida. El cierre ocurre al activar una ventana o
// al pulsar fuera de la placa.
PlasmaCore.Dialog {
    id: groupPopup

    property int groupIndex: -1
    property var dockRootItem
    // Referencia al TasksModel del applet: una sola instancia en todo el
    // dock; este popup nunca crea un modelo propio.
    property var taskModelRef

    location: PlasmaCore.Types.BottomEdge
    visible: false

    function openFor(index, anchorItem, dockItem) {
        groupIndex = index;
        dockRootItem = dockItem;
        visualParent = anchorItem;
        mainModel.rootIndex = taskModelRef.makeModelIndex(index);
        visible = true;
    }

    function close() {
        visible = false;
    }

    mainItem: Rectangle {
        id: popupSurface

        width: Math.max(260, Math.min(420, list.contentWidth + 24))
        height: Math.min(360, list.contentHeight + 20)
        radius: 22
        color: "#E90a0a0c"
        border.color: "#59ffffff"
        border.width: 1
        antialiasing: true

        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 40
            height: 1
            radius: 1
            color: "#55ff718b"
        }

        ListView {
            id: list

            anchors.fill: parent
            anchors.margins: 10
            spacing: 4
            interactive: false
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            model: DelegateModel {
                id: mainModel

                model: groupPopup.taskModelRef

                delegate: Rectangle {
                    id: windowEntry

                    width: list.width
                    height: 44
                    radius: 14
                    color: entryMouse.pressed
                        ? "#B01030"
                        : entryMouse.containsMouse ? "#33DC143C" : "transparent"
                    border.color: Qt.rgba(1, 1, 1, entryMouse.containsMouse ? 0.10 : 0)
                    border.width: 1
                    antialiasing: true

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 10

                        Kirigami.Icon {
                            source: model.decoration !== undefined ? model.decoration : ""
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            Layout.alignment: Qt.AlignVCenter
                            smooth: true
                        }

                        PlasmaComponents3.Label {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            text: model.display !== undefined ? model.display : ""
                            color: "#ffffff"
                            elide: Text.ElideMiddle
                            verticalAlignment: Text.AlignVCenter
                            maximumLineCount: 1
                        }
                    }

                    MouseArea {
                        id: entryMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (groupPopup.dockRootItem) {
                                groupPopup.dockRootItem.activateWindow(groupPopup.groupIndex, index);
                            }
                            groupPopup.close();
                        }
                    }
                }
            }
        }

        PlasmaComponents3.Label {
            anchors.centerIn: parent
            visible: list.count === 0
            text: "Sin ventanas"
            color: "#B3ffffff"
        }
    }
}
