// Initial layout for new profiles. Never remove an existing user's panels.
//
// Barra superior continua inspirada en la referencia: aplicación y atajos,
// fecha centrada y controles reales del sistema a la derecha.
var allDesktops = desktops();
for (var i = 0; i < allDesktops.length; i++) {
    var desktop = allDesktops[i];
    desktop.wallpaperPlugin = "org.kde.image";
    desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    desktop.writeConfig("Image", "file:///usr/share/wallpapers/DylanOS/DylanOS-Dark.png");
}

var panelUnit = (typeof gridUnit === "number" && gridUnit > 0) ? gridUnit : 18;
var altoBarra = 42;
var superior = new Panel;
superior.location = "top";
superior.height = altoBarra;
superior.floating = false;
superior.lengthMode = "fill";
superior.hiding = "letwindowscover";
superior.opacity = "translucent";

// Kicker ofrece el menú de aplicaciones compacto, con el logo oficial.
var launcher = superior.addWidget("org.kde.plasma.kicker");
launcher.currentConfigGroup = ["General"];
launcher.writeConfig("icon", "distributor-logo-dylanos");
superior.addWidget("com.dylanos.activeapp");
superior.addWidget("org.kde.plasma.panelspacer");
superior.addWidget("com.dylanos.topclock");
superior.addWidget("org.kde.plasma.panelspacer");

var botones = ["org.kde.plasma.networkmanagement", "org.kde.plasma.bluetooth",
               "org.kde.plasma.battery", "com.dylanos.controlcenter",
               "org.kde.plasma.volume", "org.kde.plasma.notifications"];
for (var b = 0; b < botones.length; b++) {
    superior.addWidget(botones[b]);
}

// Dock inferior flotante de DylanOS con ocultamiento inteligente
// (dodgewindows: se esconde salvo que una ventana lo necesite; las ventanas
// maximizadas y a pantalla completa lo muestran, como el hide de Plank).
var dock = new Panel;
dock.location = "bottom";
// Altura para el perfil Big Sur dark: iconos base 70 px (escala 145 %),
// zoom hasta 84 px, reflect bajo los iconos y márgenes del panel flotante.
dock.height = 118;
dock.alignment = "center";
dock.lengthMode = "fit";
dock.floating = true;
dock.opacity = "translucent";
dock.hiding = "dodgewindows";

// DylanOS Dock: una entrada por aplicación con las ventanas agrupadas,
// click alterna foco/minimizar, popup de ventanas por app, reflect e
// indicadores por modo. La escala de iconos es del 145 % y el ocultamiento
// inteligente viene activado en las preferencias del applet. La papelera
// sigue disponible.
var dockApplet = dock.addWidget("com.dylanos.dock");
dockApplet.currentConfigGroup = ["General"];
dockApplet.writeConfig("profile", "bigSur");
dockApplet.writeConfig("zoomPercent", 145);
dockApplet.writeConfig("intelligentHide", true);
dock.addWidget("org.kde.plasma.trash");

// La bandeja va al final del dock, sin los controles ya presentes arriba:
// solo se ve su flecha y los íconos de las apps que la usan (Steam, Discord…).
var bandeja = dock.addWidget("org.kde.plasma.systemtray");
var idBandeja = bandeja.readConfig ? bandeja.readConfig("SystrayContainmentId") : null;
var dentro = (idBandeja && typeof desktopById === "function") ? desktopById(idBandeja) : null;
if (dentro) {
    dentro.currentConfigGroup = ["General"];
    var arriba = botones.concat(["org.kde.plasma.mediacontroller"]);
    var extra = String(dentro.readConfig("extraItems") || "").split(",").filter(function (item) {
        return item.length > 0 && arriba.indexOf(item) < 0;
    });
    dentro.writeConfig("hiddenItems", arriba.concat(extra).join(","));
    // extraItems va al último: la bandeja ya cargó su configuración al
    // crearse y solo la vuelve a leer (con hiddenItems) cuando cambia esta
    // lista. Al revés, en el primer inicio se colaban el brillo y el teclado.
    dentro.writeConfig("extraItems", extra.join(","));
}

// La barra superior reserva una sola franja del escritorio.
var reservaArriba = altoBarra;

// Accesos de la referencia: solo en el primer escritorio, a la izquierda.
if (allDesktops.length > 0 && typeof screenGeometry === "function") {
    var escritorio = allDesktops[0];
    var pantalla = screenGeometry(escritorio.screen);
    if (pantalla && pantalla.width > 0 && pantalla.height > 0) {
        var x = Math.round(panelUnit * 2);
        var y = reservaArriba + Math.round(panelUnit);
        var accesos = escritorio.addWidget("com.dylanos.desktop-shortcuts", x, y, 112, 420);
        var geometria = "Applet-" + accesos.id + ":" + x + "," + y + ",112,420,0;";
        escritorio.currentConfigGroup = [];
        escritorio.writeConfig("ItemGeometries-" + pantalla.width + "x" + pantalla.height, geometria);
        escritorio.writeConfig("ItemGeometriesHorizontal", geometria);
    }
}
