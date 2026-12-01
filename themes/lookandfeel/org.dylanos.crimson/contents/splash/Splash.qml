import QtQuick
import QtQuick.Effects
import QtCore

// Pantalla de bienvenida tras autenticar en DylanOS Login Manager.
// KSplashQML controla `stage` (0..6); la animación arranca de inmediato en
// stage 0 con el fondo de escritorio difuminado, foto circular y luces orbitales.
Item {
    id: root
    property int stage: 0
    width: 1280
    height: 800

    readonly property string homeUrl: {
        const loc = String(StandardPaths.writableLocation(StandardPaths.HomeLocation) || "");
        return loc.replace(/\/+$/, "");
    }
    readonly property string stateUrl: {
        const loc = String(StandardPaths.writableLocation(StandardPaths.GenericStateLocation) || "");
        return loc.replace(/\/+$/, "");
    }
    readonly property string fallbackUsername: {
        if (!homeUrl)
            return "usuario";
        const parts = homeUrl.split("/");
        const last = parts[parts.length - 1];
        return last && last.length > 0 ? last : "usuario";
    }
    property string resolvedUsername: ""
    property string kuserFaceUrl: ""
    readonly property string realUsername: resolvedUsername.length > 0 ? resolvedUsername : fallbackUsername

    // Solo fondos de escritorio reales (nunca el de la pantalla de bloqueo).
    readonly property var wallpaperCandidates: [
        stateUrl ? (stateUrl + "/dylanos/desktop-wallpaper") : "",
        "file:///usr/share/wallpapers/DylanOS/dylanos-default.png",
        "file:///usr/share/wallpapers/DylanOS/DylanOS-Dark.png"
    ].filter(u => u.length > 0)
    property int wallpaperIndex: 0

    readonly property var avatarCandidates: {
        const list = [];
        if (homeUrl) {
            list.push(homeUrl + "/.face");
            list.push(homeUrl + "/.face.icon");
        }
        if (kuserFaceUrl && kuserFaceUrl.length > 0)
            list.push(kuserFaceUrl);
        list.push("file:///var/lib/AccountsService/icons/" + realUsername);
        list.push("file:///var/lib/dylanos/login-manager/fotos/" + realUsername);
        return list;
    }
    property int avatarIndex: 0
    readonly property bool hasAvatarImage: avatarImage.status === Image.Ready

    property bool entered: false
    readonly property bool exiting: stage >= 6
    readonly property bool orbitsActive: !exiting

    // Intentamos consultar KUser opcionalmente (disponible en Plasma/KSplashQML;
    // en entornos sin KF6 CoreAddons cae de forma limpia al usuario de $HOME).
    Component.onCompleted: {
        try {
            const probe = Qt.createQmlObject(
                'import QtQuick; import org.kde.coreaddons as KCA; Item { property var user: KCA.KUser {} }',
                root,
                "kuserProbe"
            );
            if (probe && probe.user) {
                if (probe.user.loginName && String(probe.user.loginName).length > 0)
                    root.resolvedUsername = String(probe.user.loginName);
                if (probe.user.faceIconUrl && String(probe.user.faceIconUrl).length > 0)
                    root.kuserFaceUrl = String(probe.user.faceIconUrl);
            }
        } catch (e) {
            // Sin org.kde.coreaddons en entorno aislado: se usa fallbackUsername y ~/.face.
        }
        root.entered = true;
    }

    // Respaldo oscuro si ninguna imagen de fondo existiera en un entorno aislado.
    Rectangle {
        anchors.fill: parent
        color: "#0A0A0E"
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#1A0D14" }
            GradientStop { position: 0.55; color: "#0A0A0E" }
            GradientStop { position: 1.0; color: "#121018" }
        }
    }

    // Fondo de pantalla del escritorio real (invisible directo; se muestra difuminado abajo).
    Image {
        id: desktopWallpaper
        anchors.fill: parent
        visible: false
        asynchronous: true
        smooth: true
        fillMode: Image.PreserveAspectCrop
        source: root.wallpaperIndex < root.wallpaperCandidates.length
            ? root.wallpaperCandidates[root.wallpaperIndex]
            : ""
        onStatusChanged: {
            if (status === Image.Error && root.wallpaperIndex + 1 < root.wallpaperCandidates.length)
                Qt.callLater(function () {
                    if (root.wallpaperIndex + 1 < root.wallpaperCandidates.length)
                        root.wallpaperIndex += 1;
                });
        }
    }

    // Desenfoque suave del fondo de pantalla del escritorio.
    MultiEffect {
        id: blurredWallpaper
        anchors.fill: desktopWallpaper
        source: desktopWallpaper
        visible: desktopWallpaper.status === Image.Ready
        blurEnabled: true
        blur: 0.88
        blurMax: 64
        autoPaddingEnabled: false
        brightness: -0.14
        saturation: 0.12
        opacity: root.entered && !root.exiting ? 1.0 : 0.0
        scale: root.exiting ? 1.0 : (root.entered ? 1.02 : 1.06)

        Behavior on opacity {
            NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 1100; easing.type: Easing.OutCubic }
        }
    }

    // Viñeta atmosférica para garantizar contraste uniforme sobre cualquier wallpaper.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#8807070A" }
            GradientStop { position: 0.5; color: "#6808080D" }
            GradientStop { position: 1.0; color: "#C4060609" }
        }
    }

    // Bloque central: avatar circular con luces planetarias orbitales y texto debajo.
    Item {
        id: welcomeStage
        anchors.centerIn: parent
        width: 440
        height: 410
        opacity: root.exiting ? 0.0 : (root.entered ? 1.0 : 0.0)
        scale: root.exiting ? 1.03 : (root.entered ? 1.0 : 0.92)

        Behavior on opacity {
            NumberAnimation { duration: root.exiting ? 320 : 460; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: root.exiting ? 320 : 580; easing.type: Easing.OutCubic }
        }

        // Sistema orbital centrado arriba del texto.
        Item {
            id: orbitalSystem
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: 288
            height: 288

            // Aura carmesí ambiental respirando suavemente detrás de la forma circular.
            Item {
                anchors.centerIn: parent
                width: 316
                height: 316
                opacity: 0.85
                scale: 1.0

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: parent.height
                    radius: width / 2
                    color: "#18DC143C"
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 244
                    height: 244
                    radius: 122
                    color: "#28DC143C"
                }

                SequentialAnimation on scale {
                    loops: Animation.Infinite
                    running: root.orbitsActive
                    NumberAnimation { from: 0.96; to: 1.04; duration: 2400; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 1.04; to: 0.96; duration: 2400; easing.type: Easing.InOutSine }
                }
                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    running: root.orbitsActive
                    NumberAnimation { from: 0.68; to: 1.0; duration: 2400; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 1.0; to: 0.68; duration: 2400; easing.type: Easing.InOutSine }
                }
            }

            // Tres órbitas concéntricas con estelas luminosas y satélites girando en su eje.
            Repeater {
                model: [
                    { diameter: 276, duration: 9800, startAngle: 24, reverse: false, arcColor: "#C8DC143C", trackColor: "#26FFFFFF", orbSize: 7 },
                    { diameter: 236, duration: 6600, startAngle: 158, reverse: true, arcColor: "#EEFF5274", trackColor: "#38DC143C", orbSize: 8 },
                    { diameter: 198, duration: 4300, startAngle: 282, reverse: false, arcColor: "#F0FF9EB3", trackColor: "#28FFFFFF", orbSize: 6 }
                ]

                delegate: Item {
                    id: orbitLayer
                    required property var modelData
                    anchors.centerIn: parent
                    width: modelData.diameter
                    height: modelData.diameter
                    rotation: modelData.startAngle

                    // Pista orbital sutil.
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.width: 1
                        border.color: orbitLayer.modelData.trackColor
                    }

                    // Estela luminosa pintada una sola vez y rotada por GPU.
                    Canvas {
                        id: arcCanvas
                        anchors.fill: parent
                        antialiasing: true
                        renderStrategy: Canvas.Cooperative
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const cx = width / 2;
                            const cy = height / 2;
                            const r = cx - 1;
                            const steps = 18;
                            const span = Math.PI * 0.42;
                            const endAngle = -Math.PI / 2;
                            const startAngle = endAngle - span;
                            for (let i = 0; i < steps; i++) {
                                const t0 = i / steps;
                                const t1 = (i + 1) / steps;
                                const a0 = startAngle + span * t0;
                                const a1 = startAngle + span * t1;
                                ctx.beginPath();
                                ctx.arc(cx, cy, r, a0, a1);
                                ctx.strokeStyle = orbitLayer.modelData.arcColor;
                                ctx.globalAlpha = t1 * t1 * 0.92;
                                ctx.lineWidth = 2.4;
                                ctx.lineCap = "round";
                                ctx.stroke();
                            }
                        }
                    }

                    // Luz planetaria principal en el extremo de la órbita.
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -Math.round(halo.height / 2) + 1
                        width: halo.width
                        height: halo.height

                        Rectangle {
                            id: halo
                            anchors.centerIn: parent
                            width: orbitLayer.modelData.orbSize * 3.4
                            height: width
                            radius: width / 2
                            color: "#48DC143C"
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: orbitLayer.modelData.orbSize * 1.9
                            height: width
                            radius: width / 2
                            color: "#BBFF4D70"
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: orbitLayer.modelData.orbSize
                            height: width
                            radius: width / 2
                            color: "#FFFFFF"
                        }
                    }

                    // Satélite secundario opuesto para balance orbital.
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - height / 2 - 1
                        width: 4
                        height: 4
                        radius: 2
                        color: "#CCFF9EB3"
                    }

                    RotationAnimator on rotation {
                        from: orbitLayer.modelData.startAngle
                        to: orbitLayer.modelData.reverse
                            ? orbitLayer.modelData.startAngle - 360
                            : orbitLayer.modelData.startAngle + 360
                        duration: orbitLayer.modelData.duration
                        loops: Animation.Infinite
                        running: root.orbitsActive
                    }
                }
            }

            // Forma circular de fondo detrás de la foto de perfil.
            Rectangle {
                id: profileBackdrop
                anchors.centerIn: parent
                width: 168
                height: 168
                radius: 84
                color: "#D40D0D12"
                border.width: 1.5
                border.color: "#80DC143C"

                // Aro especular interior.
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 4
                    radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: "#26FFFFFF"
                }

                // Brillo giratorio sutil en el borde del círculo.
                Canvas {
                    anchors.fill: parent
                    antialiasing: true
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.beginPath();
                        ctx.arc(width / 2, height / 2, width / 2 - 1.5, -Math.PI * 0.65, -Math.PI * 0.2);
                        ctx.strokeStyle = "#E6FFFFFF";
                        ctx.lineWidth = 1.6;
                        ctx.lineCap = "round";
                        ctx.stroke();
                    }
                    RotationAnimator on rotation {
                        from: 0
                        to: 360
                        duration: 5600
                        loops: Animation.Infinite
                        running: root.orbitsActive
                    }
                }

                // Máscara circular para recortar ~/.face sin bordes dentados.
                Rectangle {
                    id: avatarMask
                    anchors.centerIn: parent
                    width: 142
                    height: 142
                    radius: 71
                    visible: false
                    layer.enabled: true
                }

                // Respaldo elegante con inicial si ~/.face no existe.
                Rectangle {
                    anchors.centerIn: parent
                    width: 142
                    height: 142
                    radius: 71
                    visible: !root.hasAvatarImage
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#2A1219" }
                        GradientStop { position: 1.0; color: "#121015" }
                    }
                    border.width: 1
                    border.color: "#44DC143C"

                    Text {
                        anchors.centerIn: parent
                        text: root.realUsername.charAt(0).toUpperCase()
                        color: "#FFFFFF"
                        font.family: "Inter"
                        font.pixelSize: 52
                        font.weight: Font.DemiBold
                    }
                }

                Image {
                    id: avatarImage
                    anchors.centerIn: parent
                    width: 142
                    height: 142
                    visible: false
                    asynchronous: true
                    smooth: true
                    mipmap: true
                    fillMode: Image.PreserveAspectCrop
                    source: root.avatarIndex < root.avatarCandidates.length
                        ? root.avatarCandidates[root.avatarIndex]
                        : ""
                    onStatusChanged: {
                        if (status === Image.Error && root.avatarIndex + 1 < root.avatarCandidates.length)
                            Qt.callLater(function () {
                                if (root.avatarIndex + 1 < root.avatarCandidates.length)
                                    root.avatarIndex += 1;
                            });
                    }
                }

                MultiEffect {
                    anchors.fill: avatarImage
                    source: avatarImage
                    visible: root.hasAvatarImage
                    maskEnabled: true
                    maskSource: avatarMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 0.5
                }
            }
        }

        // Texto inferior: "Bienvenido usuario!" + estado + indicador de carga.
        Column {
            id: welcomeTextBlock
            anchors.top: orbitalSystem.bottom
            anchors.topMargin: 24
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10
            opacity: root.entered && !root.exiting ? 1.0 : 0.0
            transform: Translate {
                y: root.entered ? 0 : 14
                Behavior on y {
                    NumberAnimation { duration: 480; easing.type: Easing.OutCubic }
                }
            }

            Behavior on opacity {
                NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
            }

            Text {
                id: greetingText
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Bienvenido " + root.realUsername + "!"
                color: "#FFFFFF"
                font.family: "Inter"
                font.pixelSize: 28
                font.weight: Font.DemiBold
                font.letterSpacing: -0.4
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.stage >= 5 ? "Todo listo." : "Preparando tu espacio…"
                color: "#B3B3B3"
                font.family: "Inter"
                font.pixelSize: 13
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                topPadding: 4
                spacing: 7

                Repeater {
                    model: 5
                    Rectangle {
                        required property int index
                        width: index < root.stage ? 24 : 6
                        height: 5
                        radius: 2.5
                        color: index < root.stage ? "#DC143C" : "#3E3C46"
                        Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 300 } }
                    }
                }
            }
        }
    }
}
