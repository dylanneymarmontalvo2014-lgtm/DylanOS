# Identidad visual y escritorio

DylanOS usa una paleta oscura de azul noche con acentos cian y violeta. Los valores siguientes se derivan de los recursos SVG y de los archivos de tema existentes; no implican que todas las aplicaciones de terceros usen el mismo esquema.

<p align="center">
  <img src="../branding/wallpapers/dylanos.png" alt="Fondo de escritorio oficial de DylanOS" width="88%">
</p>

<p align="center">
  <img src="assets/palette.svg" alt="Muestras de la paleta visual de DylanOS" width="100%">
</p>

| Color | HEX | Uso de referencia |
|---|---|---|
| Azul noche | `#10172C` | Fondo de GRUB y superficies profundas |
| Azul marino | `#171D30` | Ventanas y elementos de Plasma |
| Azul selección | `#4664B9` | Selección en el esquema de Plasma |
| Cian | `#7CE7FF` | Acento y estados activos |
| Violeta | `#7D77FF` | Acento secundario del icono |
| Blanco frío | `#EBF1FF` | Texto sobre fondos oscuros |

## Qué instala el constructor

- `branding/logo.svg`, `branding/icons/dylanos.svg` y `branding/wallpapers/`: identidad de la distribución, icono de aplicación y fondos.
- `themes/plasma/DylanOS.colors` junto con `configs/plasma/kdeglobals`: esquema de colores inicial para cuentas creadas desde `/etc/skel`.
- `themes/gtk/`: preferencias GTK de Breeze y preferencia por tema oscuro.
- `themes/sddm/10-dylanos.conf`: selecciona el greeter Breeze incluido en el sistema; no es un tema SDDM totalmente nuevo.
- `themes/grub/` y `branding/splash/`: recursos y configuración de GRUB y Plymouth.
- `configs/plasma/dylanos-welcome*.desktop`: entrada del menú de aplicaciones y autoinicio de bienvenida.

El escritorio conserva componentes de Breeze. Los temas de aplicaciones GTK/Qt pueden variar según la aplicación y su propia configuración.

## Tema oscuro y tema claro

DylanOS trae dos temas globales de Plasma, los dos con la misma disposición de escritorio:

| Tema global | Esquema de color | Iconos | Fondo |
|---|---|---|---|
| **DylanOS** (`org.dylanos.desktop`, por defecto) | `DylanOS`: azul noche, acentos cian y violeta | `breeze-dark` | variante oscura |
| **DylanOS Claro** (`org.dylanos.light.desktop`) | `DylanOSLight`: blancos fríos, acento azul `#4664B9` y violeta | `breeze` | variante clara |

Los dos esquemas definen todos los grupos de color de Plasma (ventana, vista, botón, cabecera, tooltip, complementario y selección), así que la barra, el dock, los menús y los avisos usan la paleta de DylanOS en vez de los colores de Breeze. Para cambiar de uno a otro: **Configuración del sistema → Colores y temas → Tema global**.

El fondo se instala como paquete de Plasma en `/usr/share/wallpapers/DylanOS/`, con `images/` (claro) e `images_dark/` (oscuro): Plasma elige solo la variante según el esquema de color activo.

<p align="center">
  <img src="assets/widgets-oscuro.png" alt="Diseño Órbita de DylanOS con el tema oscuro: tres islas arriba, dock y widget Órbita" width="49%">
  <img src="assets/widgets-claro.png" alt="Diseño Órbita de DylanOS con el tema claro" width="49%">
</p>

## Diseño Órbita: islas, dock y widgets

La disposición está en `themes/plasma/layout/org.kde.plasma.desktop-layout.js` y se copia a los dos temas globales. Plasma la ejecuta la primera vez que una cuenta nueva abre sesión (también la sesión live) y cada vez que se aplica un tema global DylanOS con «Disposición del escritorio» marcado.

- **Islas sueltas arriba en vez de una barra**, como en el boceto Órbita:
  - a la izquierda, el botón redondo del menú (`branding/icons/dylanos-orbita.svg`);
  - al centro, la **isla oscura** (`themes/plasma/plasmoids/org.dylanos.isla`): sin música muestra la hora y la fecha; cuando algo suena se estira con la portada, la canción, unas barras que se mueven y la hora, y un clic la pausa o la sigue. Es oscura también con el tema claro, como una isla dinámica;
  - a la derecha, un círculo por botón: red, volumen, batería y avisos.

  Son paneles flotantes de 48 px. Los círculos llevan largo fijo y desplazamiento, porque Plasma no respeta el desplazamiento de los paneles «ajustar al contenido». Todos esquivan las ventanas en vez de reservar espacio: en Wayland, KWin pone uno debajo de otro los paneles de un mismo borde que reservan espacio, así que es la única forma de tenerlos en la misma fila. Cuando una ventana los tapa (por ejemplo, una maximizada) se esconden, y vuelven al acercar el puntero al borde de arriba.
- **Dock inferior:** flotante, centrado, del tamaño de su contenido y se aparta cuando una ventana lo tapa. Trae Dolphin, Firefox ESR, Konsole, Discover y Configuración del sistema, más la papelera, con los íconos normales de cada app. Al final va la bandeja del sistema, solo con su flecha y los íconos de las apps que la usan (Steam, Discord…); lo que ya tiene su círculo arriba no se repite.
- **Widget Órbita:** a la derecha del escritorio, sobre los anillos del fondo (a la izquierda taparía el logo), la hora dentro de un círculo con un anillo en degradado cian → violeta que marca cuánto va del día, otro delgado con los segundos y una píldora con el porcentaje del día. Debajo, tres burbujas con el uso de CPU, memoria y disco. Usa la paleta del boceto y su versión clara. La posición queda guardada para la resolución de la pantalla, así que no se mueve al reiniciar la sesión; en pantallas bajitas se encoge para no chocar con el dock.

La forma de píldora la da el estilo de Plasma **DylanOS** (`themes/plasma/desktoptheme/DylanOS`, instalado en `/usr/share/plasma/desktoptheme/` y elegido de serie con `configs/plasma/plasmarc` y los temas globales). Solo trae el fondo de los paneles: esquinas de la mitad del alto, borde de 1 px, máscara para el desenfoque y sombra; todo lo demás lo toma de Breeze y los colores salen del esquema activo, así que sirve igual con el tema oscuro y con el claro. Ese SVG no se edita a mano: se genera con `scripts/gen-panel-background.py` (radio, borde, sombra y márgenes están arriba del script).

El widget es propio (`themes/plasma/plasmoids/org.dylanos.sistema`, instalado en `/usr/share/plasma/plasmoids/`). Lee los sensores de `ksystemstats` y toma los colores del esquema activo. Se usa en vez de los monitores de sistema de Plasma porque en Plasma 6.3 esos monitores salen vacíos cuando una disposición inicial los crea por script, hasta reiniciar la sesión. También aparece en «Añadir widgets» como **DylanOS Órbita: hora y sistema**.

<p align="center">
  <img src="assets/escritorio-oscuro.png" alt="Diseño Órbita con el tema oscuro, el menú abierto y Dolphin" width="49%">
  <img src="assets/escritorio-claro.png" alt="Diseño Órbita con el tema claro, el menú abierto y Dolphin" width="49%">
</p>

La pantalla de bloqueo usa siempre el fondo oscuro (`configs/plasma/kscreenlockerrc`), porque su reloj es blanco y no se leería sobre el fondo claro.

Las cuentas que ya existían conservan su disposición; para pasarlas a la de DylanOS, aplica el tema global con «Disposición del escritorio» marcado.

## Fondo de pantalla

Las cuentas nuevas reciben el fondo DylanOS desde la disposición inicial. Para aplicar la imagen oscura a una sesión de Plasma que ya existía:

```bash
dylanos-wallpaper
```

El comando usa el helper `plasma-apply-wallpaperimage`, requiere una sesión gráfica KDE activa y solo modifica la configuración del usuario actual. Consulta [Herramientas](commands.md#dylanos-wallpaper).
