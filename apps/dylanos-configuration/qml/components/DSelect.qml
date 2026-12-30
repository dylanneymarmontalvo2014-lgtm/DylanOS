import QtQuick
import QtQuick.Controls.Basic
import org.dylanos.configuration

// Selector del prototipo: botón de campo con menú emergente de opciones.
// Con `searchable` muestra un filtro (listas largas como las zonas horarias).
Button {
    id: root
    property string value: ""
    property var options: []
    property int menuWidth: 220
    property bool searchable: false
    property string placeholder: "—"
    signal picked(string value)

    property string _pending: ""
    readonly property string shown: _pending !== "" ? _pending : value
    onValueChanged: _pending = ""
    Connections {
        target: System
        function onActionFailed() { root._pending = "" }
    }
    property string _filter: ""
    readonly property var _visibleOptions: {
        const q = root._filter.toLowerCase()
        if (q === "")
            return root.options
        return root.options.filter(function (o) { return String(o).toLowerCase().includes(q) })
    }
    readonly property int motionDuration: CrimsonGlass.effectiveEffects.animations
                                          ? Math.min(180, CrimsonGlass.settings.animationDuration)
                                          : 0

    width: menuWidth
    height: 40
    leftPadding: 12
    rightPadding: 12

    background: Rectangle {
        radius: Theme.radiusControl
        color: Theme.c.field
        border.width: 1
        border.color: root.down || root.hovered ? Theme.glassBorder : Theme.c.border

        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 2 }
            height: 1
            color: Theme.glassSpecular
            opacity: 0.14
        }
    }
    contentItem: Item {
        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: chevron.left
            anchors.rightMargin: 8
            text: root.shown !== "" ? root.shown : root.placeholder
            color: root.shown !== "" ? Theme.c.text : Theme.c.textDim
            font.pixelSize: 14
            elide: Text.ElideRight
        }
        LucideIcon {
            id: chevron
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            name: "chevron-down"
            color: Theme.c.textDim
            size: 16
            rotation: popup.visible ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: root.motionDuration; easing.type: Easing.OutCubic } }
        }
    }
    enabled: options.length > 0
    opacity: enabled ? 1.0 : 0.5
    onClicked: {
        root._filter = ""
        popup.open()
    }

    Popup {
        id: popup
        y: parent.height + 6
        width: Math.max(root.width, 180)
        height: Math.min(list.contentHeight + (root.searchable ? 58 : 12), root.searchable ? 340 : 260)
        padding: 6
        onOpened: {
            if (root.searchable)
                filterInput.forceActiveFocus()
            const i = root._visibleOptions.indexOf(root.shown)
            if (i >= 0)
                list.positionViewAtIndex(i, ListView.Center)
        }
        background: Rectangle {
            radius: 12
            color: Theme.c.menuBg
            border.width: 1
            border.color: Theme.glassBorder

            Rectangle {
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 3 }
                height: 1
                color: Theme.glassSpecular
                opacity: 0.24
            }
        }
        contentItem: Column {
          spacing: 6
          Rectangle {
            visible: root.searchable
            width: parent.width
            height: 40
            radius: 8
            color: Theme.c.field
            border.width: 1
            border.color: filterInput.activeFocus ? Theme.accent : Theme.c.border
            LucideIcon {
                id: filterIcon
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                name: "search"
                color: Theme.c.textDim
                size: 15
            }
            TextInput {
                id: filterInput
                anchors.left: filterIcon.right
                anchors.right: parent.right
                anchors.leftMargin: 8
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.c.text
                font.pixelSize: 14
                clip: true
                text: root._filter
                onTextChanged: root._filter = text
                Keys.onReturnPressed: {
                    if (root._visibleOptions.length > 0) {
                        root._pending = root._visibleOptions[0]
                        root.picked(root._visibleOptions[0])
                        popup.close()
                    }
                }
                Keys.onEscapePressed: popup.close()
            }
          }
          ListView {
            id: list
            width: parent.width
            height: popup.height - popup.padding * 2 - (root.searchable ? 46 : 0)
            clip: true
            model: root._visibleOptions
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            delegate: ItemDelegate {
                required property var modelData
                required property int index
                width: list.width
                height: 36
                background: Rectangle {
                    radius: 8
                    color: parent.hovered ? Theme.c.surfaceStrong : "transparent"
                }
                contentItem: Item {
                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData
                        color: modelData === root.shown ? Theme.accentStrong : Theme.c.text
                        font.pixelSize: 14
                        elide: Text.ElideRight
                        width: parent.width - 24
                    }
                    LucideIcon {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: modelData === root.shown
                        name: "check"
                        color: Theme.accentStrong
                        size: 15
                    }
                }
                onClicked: {
                    popup.close()
                    if (modelData === root.shown)
                        return
                    root._pending = modelData
                    root.picked(modelData)
                }
            }
          }
        }
    }
}
