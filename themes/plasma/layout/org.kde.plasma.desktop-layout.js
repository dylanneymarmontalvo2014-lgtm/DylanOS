// Disposición inicial de DylanOS para Plasma 6.
// Plasma la ejecuta la primera vez que una cuenta nueva abre sesión y al
// aplicar el tema global DylanOS (oscuro o claro) con «Disposición del escritorio».

// Barra superior: lanzador, ventana activa, reloj al centro y bandeja.
var barra = new Panel;
barra.location = "top";
barra.height = 2 * Math.ceil(gridUnit * 1.7 / 2);
barra.floating = false;
barra.opacityMode = "adaptive";

var lanzador = barra.addWidget("org.kde.plasma.kickoff");
lanzador.currentConfigGroup = ["General"];
lanzador.writeConfig("icon", "dylanos");
lanzador.writeConfig("favoritesDisplay", 0);

barra.addWidget("org.kde.plasma.windowlist");
barra.addWidget("org.kde.plasma.panelspacer");

var reloj = barra.addWidget("org.kde.plasma.digitalclock");
reloj.currentConfigGroup = ["Appearance"];
reloj.writeConfig("showDate", true);
reloj.writeConfig("dateDisplayFormat", "BesideTime");
reloj.writeConfig("dateFormat", "custom");
reloj.writeConfig("customDateFormat", "ddd d MMM");

barra.addWidget("org.kde.plasma.panelspacer");
barra.addWidget("org.kde.plasma.systemtray");

// Dock inferior: flotante, centrado, del tamaño de su contenido y se aparta
// cuando una ventana lo tapa.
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

// Escritorio: fondo DylanOS (claro u oscuro según el esquema) y widgets
// en una columna a la derecha: tarjeta DylanOS (hora, fecha, CPU y memoria)
// y una nota de bienvenida. scripts/build.sh antepone DYLANOS_TEMA
// ("oscuro" o "claro") al instalar esta disposición en cada tema global.
var temaClaro = (typeof DYLANOS_TEMA !== "undefined" && DYLANOS_TEMA === "claro");
var escritorios = desktopsForActivity(currentActivity());
for (var i = 0; i < escritorios.length; i++) {
    var escritorio = escritorios[i];
    escritorio.wallpaperPlugin = "org.kde.image";
    escritorio.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    escritorio.writeConfig("Image", "file:///usr/share/wallpapers/DylanOS/");

    if (i > 0) {
        continue;
    }

    var pantalla = screenGeometry(escritorio.screen);
    var ancho = Math.round(gridUnit * 17);
    var margen = Math.round(gridUnit * 2);
    var x = pantalla.width - ancho - margen;
    var y = barra.height + margen;
    var geometrias = [];

    function colocar(widget, wx, wy, wancho, walto) {
        geometrias.push("Applet-" + widget.id + ":" + wx + "," + wy + "," + wancho + "," + walto + ",0;");
    }

    var altoSistema = Math.round(gridUnit * 14);
    colocar(escritorio.addWidget("org.dylanos.sistema", x, y, ancho, altoSistema), x, y, ancho, altoSistema);
    y += altoSistema + gridUnit;

    var altoNotas = Math.round(gridUnit * 10);
    var notas = escritorio.addWidget("org.kde.plasma.notes", x, y, ancho, altoNotas);
    notas.currentConfigGroup = ["General"];
    notas.writeConfig("noteId", "dylanos-bienvenida");
    notas.writeConfig("color", temaClaro ? "translucent" : "translucent-light");
    colocar(notas, x, y, ancho, altoNotas);

    // Guarda las posiciones: sin esto Plasma acomoda los widgets arriba a la
    // izquierda la siguiente vez que arranca.
    escritorio.currentConfigGroup = [];
    escritorio.writeConfig("ItemGeometries-" + pantalla.width + "x" + pantalla.height, geometrias.join(""));
    escritorio.writeConfig("ItemGeometriesHorizontal", geometrias.join(""));
}
