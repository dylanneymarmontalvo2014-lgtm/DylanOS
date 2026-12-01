// Initial layout for new profiles. Never remove an existing user's panels.
//
// Diseño Órbita en Crimson: arriba no hay una barra sino islas sueltas.
// - A la izquierda, el botón redondo del menú con el logotipo de DylanOS.
// - Al centro, la isla negra con la hora y lo que está sonando
//   (com.dylanos.isla).
// - A la derecha, una píldora con Spotlight, red, volumen, batería y el
//   Centro de Control.
// Abajo va el DylanOS Dock, con la papelera y la bandeja del sistema al final.
// El estilo de Plasma (scripts/gen-panel-background.py) les da la forma de
// píldora o de círculo.
//
// Las islas esquivan las ventanas en vez de reservar espacio: en Wayland,
// KWin pone uno debajo de otro los paneles de un mismo borde que reservan
// espacio, y un panel que no reserva queda debajo de los que sí. Así todas
// quedan en la misma fila; cuando una ventana las tapa se esconden y vuelven
// al acercar el puntero al borde de arriba.
//
// Son solo tres islas a propósito: Plasma reserva para los íconos y widgets
// del escritorio el grueso de CADA panel de arriba como si estuvieran
// apilados (64 px por isla flotante). Con un círculo por botón eran siete
// islas y 448 px del escritorio perdidos.
var allDesktops = desktops();
for (var i = 0; i < allDesktops.length; i++) {
    var desktop = allDesktops[i];
    desktop.wallpaperPlugin = "org.kde.image";
    desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    desktop.writeConfig("Image", "file:///usr/share/wallpapers/DylanOS/dylanos-default.png");
}

var panelUnit = (typeof gridUnit === "number" && gridUnit > 0) ? gridUnit : 18;
var altoIsla = 48;
// Una isla de un solo ícono mide 4 px más de ancho que de alto (el margen
// que Plasma deja entre applets). Los paneles de largo fijo cuentan además el
// margen flotante de 8 px de cada lado.
var anchoBoton = altoIsla + 4;
var margenFlotante = 8;

function isla(alineacion) {
    var panel = new Panel;
    panel.location = "top";
    panel.height = altoIsla;
    panel.floating = true;
    panel.lengthMode = "fit";
    panel.alignment = alineacion;
    panel.hiding = "dodgewindows";
    panel.opacity = "translucent";
    return panel;
}

// Un círculo de largo fijo: Plasma no respeta el desplazamiento de los
// paneles «ajustar al contenido» y además los deja un poco más anchos.
function circulo(alineacion, desplazamiento) {
    var panel = isla(alineacion);
    panel.lengthMode = "custom";
    panel.minimumLength = anchoBoton + 2 * margenFlotante;
    panel.maximumLength = anchoBoton + 2 * margenFlotante;
    panel.length = anchoBoton + 2 * margenFlotante;
    panel.offset = desplazamiento;
    return panel;
}

// Botón del menú: un círculo con la D.
var launcher = circulo("left", 0).addWidget("org.kde.plasma.kickoff");
launcher.currentConfigGroup = ["General"];
launcher.writeConfig("icon", "distributor-logo-dylanos");

// Isla central: la hora y, cuando algo suena, la canción.
isla("center").addWidget("com.dylanos.isla");

// Píldora de la derecha. DylanOS NO incluye el cambiador de escritorios
// (org.kde.plasma.pager): los escritorios virtuales se gestionan con los
// atajos de KWin y el dock.
var botones = ["com.dylanos.search", "org.kde.plasma.networkmanagement",
               "org.kde.plasma.volume", "org.kde.plasma.battery",
               "com.dylanos.controlcenter"];
var derecha = isla("right");
for (var b = 0; b < botones.length; b++) {
    derecha.addWidget(botones[b]);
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

// La bandeja va al final del dock, sin lo que ya tiene su círculo arriba:
// solo se ve su flecha y los íconos de las apps que la usan (Steam, Discord…).
var bandeja = dock.addWidget("org.kde.plasma.systemtray");
var idBandeja = bandeja.readConfig ? bandeja.readConfig("SystrayContainmentId") : null;
var dentro = (idBandeja && typeof desktopById === "function") ? desktopById(idBandeja) : null;
if (dentro) {
    dentro.currentConfigGroup = ["General"];
    var arriba = botones.concat(["org.kde.plasma.notifications", "org.kde.plasma.mediacontroller"]);
    var extra = String(dentro.readConfig("extraItems") || "").split(",").filter(function (item) {
        return item.length > 0 && arriba.indexOf(item) < 0;
    });
    dentro.writeConfig("hiddenItems", arriba.concat(extra).join(","));
    // extraItems va al último: la bandeja ya cargó su configuración al
    // crearse y solo la vuelve a leer (con hiddenItems) cuando cambia esta
    // lista. Al revés, en el primer inicio se colaban el brillo y el teclado.
    dentro.writeConfig("extraItems", extra.join(","));
}

// Lo que Plasma reserva arriba: 64 px por cada isla flotante.
var reservaArriba = 3 * (altoIsla + 2 * margenFlotante);

// Widget Órbita a la derecha del escritorio: la hora dentro de un anillo
// carmesí y las burbujas de CPU, memoria y disco. Los widgets de la galería
// (reloj, calendario y clima) los pone dylanos-widget-layout a la izquierda,
// solo en el sistema instalado.
if (allDesktops.length > 0 && typeof screenGeometry === "function") {
    var escritorio = allDesktops[0];
    var pantalla = screenGeometry(escritorio.screen);
    if (pantalla && pantalla.width > 0 && pantalla.height > 0) {
        // En pantallas bajitas el widget se encoge para no chocar con el dock.
        var ancho = Math.round(panelUnit * 19);
        var alto = Math.round(panelUnit * 26);
        var libre = pantalla.height - reservaArriba - dock.height - 2 * margenFlotante - 2 * panelUnit;
        if (alto > libre) {
            ancho = Math.round(ancho * libre / alto);
            alto = Math.round(libre);
        }
        var x = pantalla.width - ancho - Math.round(Math.max(panelUnit * 2, pantalla.width * 0.05));
        var y = reservaArriba + Math.round(panelUnit);
        var orbita = escritorio.addWidget("com.dylanos.orbita", x, y, ancho, alto);

        // Guarda la posición: sin esto Plasma acomoda el widget arriba a la
        // izquierda la siguiente vez que arranca.
        var geometria = "Applet-" + orbita.id + ":" + x + "," + y + "," + ancho + "," + alto + ",0;";
        escritorio.currentConfigGroup = [];
        escritorio.writeConfig("ItemGeometries-" + pantalla.width + "x" + pantalla.height, geometria);
        escritorio.writeConfig("ItemGeometriesHorizontal", geometria);
    }
}
