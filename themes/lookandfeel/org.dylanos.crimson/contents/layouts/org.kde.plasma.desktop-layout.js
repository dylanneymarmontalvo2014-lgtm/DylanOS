// Initial layout for new profiles. Never remove an existing user's panels.
//
// Barra superior continua inspirada en la referencia: aplicación activa,
// fecha centrada y controles reales del sistema a la derecha.
var allDesktops = desktops();
for (var i = 0; i < allDesktops.length; i++) {
    var desktop = allDesktops[i];
    desktop.wallpaperPlugin = "org.kde.image";
    desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    desktop.writeConfig("Image", "file:///usr/share/wallpapers/DylanOS/DylanOS-Dark.png");
}

// Tamaños de la referencia (1920x1080) a escala de la pantalla detectada.
var pantallaInicial = (typeof screenGeometry === "function") ? screenGeometry(0) : null;
var escala = 1;
if (pantallaInicial && pantallaInicial.width > 0 && pantallaInicial.height > 0) {
    escala = Math.max(0.4, Math.min(2, Math.min(pantallaInicial.width / 1920, pantallaInicial.height / 1080)));
}
// La barra no baja de 20 px: por debajo el menú y la bandeja no caben.
var altoBarra = Math.max(20, Math.round(26 * escala));
var superior = new Panel;
superior.location = "top";
superior.height = altoBarra;
superior.floating = false;
superior.lengthMode = "fill";
superior.hiding = "letwindowscover";
superior.opacity = "translucent";

// Una barra de 26 px no admite relleno lateral del tema (Plasma lo limita a
// 2 px): logo y bandeja quedan 6 px más adentro con separadores fijos de 2 px
// (Plasma suma 4 px de espaciado entre applets).
function separador(panel, largo) {
    var hueco = panel.addWidget("org.kde.plasma.panelspacer");
    hueco.currentConfigGroup = ["General"];
    hueco.writeConfig("expanding", false);
    hueco.writeConfig("length", largo);
    return hueco;
}
separador(superior, 2);

// Kicker ofrece el menú de aplicaciones compacto, con el logo oficial.
var launcher = superior.addWidget("org.kde.plasma.kicker");
launcher.currentConfigGroup = ["General"];
launcher.writeConfig("icon", "distributor-logo-dylanos");
superior.addWidget("com.dylanos.activeapp");
superior.addWidget("org.kde.plasma.panelspacer");
superior.addWidget("com.dylanos.topclock");
superior.addWidget("org.kde.plasma.panelspacer");

var botones = ["org.kde.plasma.battery", "org.kde.plasma.bluetooth",
               "org.kde.plasma.networkmanagement", "org.kde.plasma.volume",
               "org.kde.plasma.notifications", "com.dylanos.controlcenter"];

var dock = new Panel;
dock.location = "bottom";
dock.height = Math.round(112 * escala);
dock.alignment = "center";
dock.lengthMode = "fit";
dock.floating = true;
dock.opacity = "translucent";
dock.hiding = "dodgewindows";

var dockApplet = dock.addWidget("com.dylanos.dock");
dockApplet.currentConfigGroup = ["General"];
dockApplet.writeConfig("profile", "crimson");
dockApplet.writeConfig("zoomPercent", 130);
dockApplet.writeConfig("intelligentHide", true);

// La bandeja queda en la barra superior para que la papelera cierre el dock.
var bandeja = superior.addWidget("org.kde.plasma.systemtray");
var idBandeja = bandeja.readConfig ? bandeja.readConfig("SystrayContainmentId") : null;
var dentro = (idBandeja && typeof desktopById === "function") ? desktopById(idBandeja) : null;
if (dentro) {
    dentro.currentConfigGroup = ["General"];
    var arriba = botones.concat(["org.kde.plasma.mediacontroller"]);
    dentro.writeConfig("hiddenItems", arriba.join(","));
    // La referencia no tiene flecha de elementos ocultos: la bandeja no carga
    // applets extra (brillo, pantalla, discos, teclado). El brillo vive en el
    // Centro de control y la pantalla en DylanOS Configuration.
    // extraItems va al último: la bandeja ya cargó su configuración al
    // crearse y solo la vuelve a leer (con hiddenItems) cuando cambia esta
    // lista. Al revés, en el primer inicio se colaban el brillo y el teclado.
    dentro.writeConfig("extraItems", "");
}

// El escritorio live queda sin accesos. En el sistema instalado, el autostart
// ejecuta dylanos-widget-layout una vez por usuario para añadirlos.

for (var b = 0; b < botones.length; b++) {
    superior.addWidget(botones[b]);
}
separador(superior, 2);
