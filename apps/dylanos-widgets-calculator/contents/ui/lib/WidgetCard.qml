import QtQuick
import org.kde.plasma.core as PlasmaCore
import "WidgetReveal.js" as RevealMotion
import "WidgetTokens.js" as Tokens

/*
 * Superficie Crimson Glass de un widget.
 *
 * Material translúcido con borde especular superior, reflejo interior y sombra
 * suave, según docs/crimson-glass.md: la tarjeta NO decide si hay blur. El
 * compositor aplica el desenfoque del escritorio; aquí solo se fija el
 * relleno, el borde y la sombra. En modo rendimiento el relleno es
 * prácticamente opaco y la sombra desaparece.
 *
 * El degradado es deliberado: una tarjeta de color plano sobre un fondo oscuro
 * se lee como un hueco negro, no como vidrio.
 */
Item {
    id: surface

    property string variant: PlasmaCore.Theme.textColor.hsvValue > 0.5 ? Tokens.variantDark : Tokens.variantLight
    // Estado que publica Crimson Glass (modo bajo consumo / llvmpipe).
    property bool performanceMode: false
    property bool showShadow: true

    readonly property color fillColor: Tokens.materialFill[variant]
                                        || Tokens.materialFill[Tokens.variantDark]
    readonly property color fillTop: Tokens.materialFillTop[variant]
                                        || Tokens.materialFillTop[Tokens.variantDark]
    readonly property real fillOpacity: performanceMode
                                        ? Tokens.materialOpacityPerformance
                                        : Tokens.materialOpacity
    readonly property color textColor: Tokens.materialText[variant]
                                        || Tokens.materialText[Tokens.variantDark]
    readonly property color textSecondaryColor: Tokens.materialTextSecondary[variant]
                                        || Tokens.materialTextSecondary[Tokens.variantDark]

    readonly property bool inPlasmaShell: Qt.application.name === "plasmashell"
    readonly property Item revealTarget: (surface.parent && surface.parent.isWidgetShell && surface.parent.parent)
        ? surface.parent.parent
        : surface.parent
    property real revealOffsetX: 0
    property real revealScale: 1.0
    property bool revealTransformsBound: false
    property var revealBridgeConn: null

    resources: [
        Translate {
            id: revealTranslate
            x: surface.revealOffsetX
        },
        Scale {
            id: revealScaleTransform
            xScale: surface.revealScale
            yScale: surface.revealScale
            origin.x: surface.revealTarget ? surface.revealTarget.width / 2 : 0
            origin.y: surface.revealTarget ? surface.revealTarget.height / 2 : 0
        }
    ]

    function ensureRevealTransforms() {
        if (!surface.revealTransformsBound && surface.revealTarget) {
            surface.revealTarget.transform = [revealTranslate, revealScaleTransform];
            surface.revealTransformsBound = true;
        }
    }

    function staggerOffsetMs() {
        if (!surface.revealTarget)
            return 0;
        const pos = surface.revealTarget.mapToItem(null, 0, 0);
        if (!pos || !isFinite(pos.x) || !isFinite(pos.y))
            return 0;
        return Math.min(110, Math.round(Math.max(0, pos.x + pos.y) / 14));
    }

    function revealViewportWidth() {
        if (!surface.revealTarget)
            return 0;
        let rootItem = surface.revealTarget;
        while (rootItem.parent)
            rootItem = rootItem.parent;
        return Number(rootItem.width) || 0;
    }

    function revealHorizontalOffset() {
        if (!surface.revealTarget)
            return 0;
        const pos = surface.revealTarget.mapToItem(null, 0, 0);
        return RevealMotion.horizontalOffset(
            Number(pos.x), Number(surface.revealTarget.width), revealViewportWidth());
    }

    function startWidgetReveal(baseDelayMs) {
        if (!surface.inPlasmaShell || !surface.revealTarget)
            return;
        ensureRevealTransforms();
        revealDelayTimer.stop();
        revealAnim.stop();
        surface.revealTarget.opacity = 0.0;
        surface.revealOffsetX = revealHorizontalOffset();
        surface.revealScale = 0.94;
        revealSafetyTimer.restart();
        revealDelayTimer.interval = Math.max(0, baseDelayMs) + staggerOffsetMs();
        revealDelayTimer.start();
    }

    Timer {
        id: revealDelayTimer
        repeat: false
        onTriggered: {
            if (surface.revealTarget)
                revealAnim.start();
        }
    }

    Timer {
        id: revealSafetyTimer
        interval: 1800
        repeat: false
        onTriggered: {
            if (surface.revealTarget && surface.revealTarget.opacity < 1.0 && !revealAnim.running)
                revealAnim.start();
        }
    }

    ParallelAnimation {
        id: revealAnim
        onStarted: revealSafetyTimer.stop()
        NumberAnimation {
            target: surface.revealTarget
            property: "opacity"
            to: 1.0
            duration: 280
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: surface
            property: "revealOffsetX"
            to: 0
            duration: 340
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: surface
            property: "revealScale"
            to: 1.0
            duration: 340
            easing.type: Easing.OutCubic
        }
    }

    Component.onCompleted: {
        if (!surface.inPlasmaShell || !surface.revealTarget)
            return;
        let splashActive = false;
        try {
            const bridgeProbe = Qt.createQmlObject(
                'import QtQuick; import org.dylanos.reveal 1.0; QtObject { readonly property bool active: RevealBridge.splashActive }',
                surface,
                "RevealProbe"
            );
            if (bridgeProbe)
                splashActive = Boolean(bridgeProbe.active);
            surface.revealBridgeConn = Qt.createQmlObject(
                'import QtQuick; import org.dylanos.reveal 1.0; Connections { target: RevealBridge; function onRevealRequested(delayMs) { surface.startWidgetReveal(delayMs); } }',
                surface,
                "RevealBridgeConn"
            );
        } catch (e) {
            // Entorno sin plugin org.dylanos.reveal: animación local de respaldo.
        }
        if (splashActive) {
            ensureRevealTransforms();
            surface.revealTarget.opacity = 0.0;
            surface.revealOffsetX = revealHorizontalOffset();
            surface.revealScale = 0.94;
            revealSafetyTimer.restart();
        } else {
            startWidgetReveal(80);
        }
    }

    // Sombra suave: se desvanece en modo rendimiento para no gastar blur.
    Rectangle {
        anchors.fill: card
        anchors.topMargin: surface.showShadow && !surface.performanceMode
                           ? Tokens.space4 : 0
        radius: card.radius
        color: "#B0000000"
        visible: surface.showShadow && !surface.performanceMode
    }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: Tokens.radiusWidget
        opacity: surface.fillOpacity
        antialiasing: true
        border.width: 1
        border.color: PlasmaCore.Theme.textColor.hsvValue > 0.5
                       ? Qt.rgba(1, 1, 1, surface.performanceMode ? 0.10 : 0.14)
                       : Qt.rgba(0, 0, 0, surface.performanceMode ? 0.10 : 0.14)

        /*
         * Vidrio: más luminoso arriba (luz que entra) y más profundo abajo.
         * Con `performanceMode` el degradado se aplana para que el contenido
         * gane contraste sobre un relleno casi opaco.
         */
        gradient: Gradient {
            GradientStop {
                position: 0
                color: surface.performanceMode
                       ? surface.fillColor : surface.fillTop
            }
            GradientStop {
                position: 1
                color: surface.fillColor
            }
        }

        // Reflejo especular superior: la línea de luz del material.
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Tokens.space3
            height: 1
            radius: 1
            color: PlasmaCore.Theme.textColor.hsvValue > 0.5
                   ? Qt.rgba(1, 1, 1, surface.performanceMode ? 0.06 : 0.22)
                   : Qt.rgba(0, 0, 0, surface.performanceMode ? 0.045 : 0.08)
        }

        // Halo interior muy tenue: da volumen sin ensuciar el texto.
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Tokens.radiusWidget - 1
            color: "transparent"
            border.width: 1
            border.color: PlasmaCore.Theme.textColor.hsvValue > 0.5
                               ? Qt.rgba(1, 1, 1, surface.performanceMode ? 0.03 : 0.05)
                               : Qt.rgba(0, 0, 0, surface.performanceMode ? 0.025 : 0.04)
        }
    }

    // El contenido se declara como hijos de este Item.
}
