import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    id: page

    property string cfg_profile: "crimson"
    property alias cfg_iconSize: iconSizeField.value
    property alias cfg_zoomPercent: zoomField.value
    property alias cfg_hoverSize: hoverSizeField.value
    property alias cfg_iconSpacing: spacingField.value
    property alias cfg_dockPadding: paddingField.value
    property alias cfg_backgroundOpacity: opacityField.value
    property alias cfg_cornerRadius: radiusField.value
    property string cfg_accentColor
    property alias cfg_showIndicator: indicatorField.checked
    property string cfg_indicatorMode: "dot"
    property alias cfg_showWindowCount: windowCountField.checked
    property alias cfg_showReflection: reflectionField.checked
    property alias cfg_intelligentHide: intelligentHideField.checked

    onCfg_profileChanged: profileButtons.updateChecked()

    QQC2.GroupBox {
        title: "Perfil visual"
        Layout.fillWidth: true

        RowLayout {
            id: profileButtons

            function updateChecked() {
                bigSurButton.checked = page.cfg_profile !== "crimson";
                crimsonButton.checked = page.cfg_profile === "crimson";
            }

            QQC2.Button {
                id: bigSurButton
                checkable: true
                text: "Big Sur dark"
                onClicked: page.cfg_profile = "bigSur"
            }

            QQC2.Button {
                id: crimsonButton
                checkable: true
                text: "Crimson Glass"
                onClicked: page.cfg_profile = "crimson"
            }
        }
    }

    QQC2.SpinBox {
        id: zoomField
        Kirigami.FormData.label: "Escala de iconos (%):"
        from: 100
        to: 220
        stepSize: 5
    }

    QQC2.SpinBox {
        id: iconSizeField
        Kirigami.FormData.label: "Tamaño manual del icono (48 usa la escala):"
        from: 24
        to: 96
    }

    QQC2.SpinBox {
        id: hoverSizeField
        Kirigami.FormData.label: "Tamaño máximo al pasar el cursor:"
        from: 24
        to: 140
    }

    QQC2.SpinBox {
        id: spacingField
        Kirigami.FormData.label: "Espacio entre iconos:"
        from: 0
        to: 32
    }

    QQC2.SpinBox {
        id: paddingField
        Kirigami.FormData.label: "Margen interno del dock:"
        from: 0
        to: 64
    }

    QQC2.Label {
        Kirigami.FormData.label: "Material del panel:"
        text: "En el dock inferior, el vidrio nativo se configura en Personalización → Crimson Glass."
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }

    QQC2.Slider {
        id: opacityField
        Kirigami.FormData.label: "Opacidad del widget independiente:"
        from: 0.0
        to: 1.0
        stepSize: 0.05
    }

    QQC2.SpinBox {
        id: radiusField
        Kirigami.FormData.label: "Radio del widget independiente:"
        from: 0
        to: 48
    }

    RowLayout {
        Kirigami.FormData.label: "Color de acento:"

        Rectangle {
            width: 24
            height: 24
            radius: 6
            color: page.cfg_accentColor
            border.color: "#ffffff"
            border.width: 1
        }

        QQC2.Button {
            text: "Elegir color..."
            onClicked: colorDialog.open()
        }
    }

    QQC2.ComboBox {
        id: indicatorCombo
        Kirigami.FormData.label: "Indicador de app abierta:"
        textRole: "label"
        valueRole: "value"
        model: [
            { "label": "Punto", "value": "dot" },
            { "label": "Rayitas por ventana", "value": "running" },
            { "label": "Pastilla", "value": "squircle" },
            { "label": "Sin indicador", "value": "null" }
        ]
        onCurrentValueChanged: page.cfg_indicatorMode = currentValue
        Component.onCompleted: currentIndex = indexOfValue(page.cfg_indicatorMode)
    }

    QQC2.CheckBox {
        id: indicatorField
        Kirigami.FormData.label: "Mostrar indicador:"
        text: "Dibujar el indicador de apps en ejecución"
    }

    QQC2.CheckBox {
        id: windowCountField
        Kirigami.FormData.label: "Conteo de ventanas:"
        text: "Mostrar el número de ventanas junto al icono"
    }

    QQC2.CheckBox {
        id: reflectionField
        Kirigami.FormData.label: "Reflect:"
        text: "Eco espejado bajo los iconos"
    }

    QQC2.CheckBox {
        id: intelligentHideField
        Kirigami.FormData.label: "Ocultamiento inteligente:"
        text: "Esconder el dock salvo que una ventana lo necesite"
    }

    ColorDialog {
        id: colorDialog
        selectedColor: page.cfg_accentColor
        onAccepted: page.cfg_accentColor = selectedColor
    }
}
