// Disposición «Órbita» de DylanOS para Plasma 6.
// Plasma la ejecuta la primera vez que una cuenta nueva abre sesión y al
// aplicar el tema global DylanOS (oscuro o claro) con «Disposición del escritorio».
//
// Arriba hay tres islas flotantes en vez de una barra: el botón D (un círculo),
// la cápsula central con la música y la hora, y la bandeja a la derecha. Abajo,
// el dock. El estilo de Plasma «DylanOS» les da la forma de píldora.
//
// Las islas esquivan las ventanas en vez de reservar espacio: en Wayland, KWin
// apila los paneles de un mismo borde que reservan espacio (uno debajo del
// otro), y un panel que no reserva queda debajo de los que sí. Así las tres
// quedan en la misma fila; cuando una ventana las tapa se esconden y vuelven
// al acercar el puntero al borde de arriba, como el dock.

var altoIsla = 48;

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

// Isla izquierda: solo el botón del menú, así que queda redonda.
var islaMenu = isla("left");
var lanzador = islaMenu.addWidget("org.kde.plasma.kickoff");
lanzador.currentConfigGroup = ["General"];
lanzador.writeConfig("icon", "dylanos-orbita");
lanzador.writeConfig("favoritesDisplay", 0);

// Cápsula central: lo que suena y la hora con la fecha.
var islaCentro = isla("center");
islaCentro.addWidget("org.kde.plasma.mediacontroller");
var reloj = islaCentro.addWidget("org.kde.plasma.digitalclock");
reloj.currentConfigGroup = ["Appearance"];
reloj.writeConfig("showDate", true);
reloj.writeConfig("dateDisplayFormat", "BesideTime");
reloj.writeConfig("dateFormat", "custom");
reloj.writeConfig("customDateFormat", "ddd d MMM");

// Isla derecha: red, volumen, batería, avisos y demás.
var islaBandeja = isla("right");
islaBandeja.addWidget("org.kde.plasma.systemtray");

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
