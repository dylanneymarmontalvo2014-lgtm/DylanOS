// Disposición «Órbita» de DylanOS para Plasma 6.
// Plasma la ejecuta la primera vez que una cuenta nueva abre sesión y al
// aplicar el tema global DylanOS (oscuro o claro) con «Disposición del escritorio».
//
// Arriba, como en el boceto Órbita, no hay barra sino islas sueltas:
// - a la izquierda, el botón D (un círculo con degradado);
// - al centro, la isla oscura con lo que suena y la hora (org.dylanos.isla);
// - a la derecha, un círculo por botón: red, volumen, batería y avisos.
// La bandeja (Bluetooth, portapapeles y los íconos de las apps) va al final
// del dock. El estilo de Plasma «DylanOS» les da la forma de círculo o píldora.
//
// Las islas esquivan las ventanas en vez de reservar espacio: en Wayland, KWin
// apila los paneles de un mismo borde que reservan espacio (uno debajo del
// otro), y un panel que no reserva queda debajo de los que sí. Así todas
// quedan en la misma fila; cuando una ventana las tapa se esconden y vuelven
// al acercar el puntero al borde de arriba, como el dock.

var altoIsla = 48;
// Una isla de un solo ícono mide 4 px más de ancho que de alto (el margen
// que Plasma deja entre applets). Los paneles de largo fijo cuentan además el
// margen flotante de 8 px de cada lado.
var anchoBoton = altoIsla + 4;
var margenFlotante = 8;
var hueco = 8;

function isla(alineacion) {
    var panel = new Panel;
    panel.location = "top";
    panel.height = altoIsla;
    panel.floating = true;
    panel.lengthMode = "fit";
    panel.alignment = alineacion;
    panel.hiding = "dodgewindows";
    panel.opacityMode = "translucent";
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
var lanzador = circulo("left", 0).addWidget("org.kde.plasma.kickoff");
lanzador.currentConfigGroup = ["General"];
lanzador.writeConfig("icon", "dylanos-orbita");
lanzador.writeConfig("favoritesDisplay", 0);

// Isla central.
isla("center").addWidget("org.dylanos.isla");

// Botones redondos de la derecha, de derecha a izquierda.
var botones = ["org.kde.plasma.notifications", "org.kde.plasma.battery",
               "org.kde.plasma.volume", "org.kde.plasma.networkmanagement"];
for (var b = 0; b < botones.length; b++) {
    circulo("right", b * (anchoBoton + hueco)).addWidget(botones[b]);
}

// Dock inferior: flotante, centrado, del tamaño de su contenido y se aparta
// cuando una ventana lo tapa. Los íconos son los de cada app, sin círculos.
var dock = new Panel;
dock.location = "bottom";
dock.height = 2 * Math.floor(gridUnit * 3.2 / 2);
dock.floating = true;
dock.lengthMode = "fit";
dock.alignment = "center";
dock.hiding = "dodgewindows";
dock.opacityMode = "translucent";

var tareas = dock.addWidget("org.kde.plasma.icontasks");
tareas.currentConfigGroup = ["General"];
tareas.writeConfig("launchers", [
    "applications:org.kde.dolphin.desktop",
    "applications:firefox-esr.desktop",
    "applications:org.kde.konsole.desktop",
    "applications:org.kde.discover.desktop",
    "applications:systemsettings.desktop"
].join(","));
tareas.writeConfig("iconSpacing", 2);
tareas.writeConfig("maxStripes", 1);

dock.addWidget("org.kde.plasma.marginsseparator");
dock.addWidget("org.kde.plasma.trash");

// La bandeja va al final del dock, sin lo que ya tiene su círculo arriba.
var bandeja = dock.addWidget("org.kde.plasma.systemtray");
var idBandeja = bandeja.readConfig("SystrayContainmentId");
var dentro = idBandeja ? desktopById(idBandeja) : null;
if (dentro) {
    dentro.currentConfigGroup = ["General"];
    var arriba = botones.concat(["org.kde.plasma.mediacontroller"]);
    var extra = String(dentro.readConfig("extraItems") || "").split(",").filter(function (item) {
        return item.length > 0 && arriba.indexOf(item) < 0;
    });
    // Lo demás también va escondido: en el dock solo se ve la flecha y los
    // íconos de las apps que usan la bandeja (Steam, Discord…).
    dentro.writeConfig("hiddenItems", arriba.concat(extra).join(","));
    // extraItems va al último: la bandeja ya cargó su configuración al
    // crearse y solo la vuelve a leer (con hiddenItems) cuando cambia esta
    // lista. Al revés, en el primer inicio se colaban el brillo y el teclado.
    dentro.writeConfig("extraItems", extra.join(","));
}

// Escritorio: fondo DylanOS (claro u oscuro según el esquema) y el widget
// Órbita a la derecha, sobre los anillos del fondo (a la izquierda tapaba el logo): reloj en un anillo y medidores redondos de CPU,
// memoria y disco. scripts/build.sh antepone DYLANOS_TEMA ("oscuro" o
// "claro") al instalar esta disposición en cada tema global.
var escritorios = desktopsForActivity(currentActivity());
for (var i = 0; i < escritorios.length; i++) {
    var escritorio = escritorios[i];
    escritorio.wallpaperPlugin = "org.kde.image";
    escritorio.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    escritorio.writeConfig("Image", "file:///usr/share/wallpapers/DylanOS/");

    if (i > 0) {
        continue;
    }

    // En pantallas bajitas el widget se encoge para no chocar con el dock.
    var pantalla = screenGeometry(escritorio.screen);
    var ancho = Math.round(gridUnit * 19);
    var alto = Math.round(gridUnit * 26);
    var libre = pantalla.height - altoIsla - dock.height - 6 * gridUnit;
    if (alto > libre) {
        ancho = Math.round(ancho * libre / alto);
        alto = Math.round(libre);
    }
    var x = pantalla.width - ancho - Math.round(Math.max(gridUnit * 2, pantalla.width * 0.07));
    var y = altoIsla + Math.round(gridUnit * 3);

    var orbita = escritorio.addWidget("org.dylanos.sistema", x, y, ancho, alto);

    // Guarda la posición: sin esto Plasma acomoda el widget arriba a la
    // izquierda la siguiente vez que arranca.
    var geometria = "Applet-" + orbita.id + ":" + x + "," + y + "," + ancho + "," + alto + ",0;";
    escritorio.currentConfigGroup = [];
    escritorio.writeConfig("ItemGeometries-" + pantalla.width + "x" + pantalla.height, geometria);
    escritorio.writeConfig("ItemGeometriesHorizontal", geometria);
}
