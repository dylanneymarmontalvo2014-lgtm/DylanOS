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
  <img src="assets/widgets-oscuro.png" alt="DylanOS con el tema oscuro" width="49%">
  <img src="assets/widgets-claro.png" alt="DylanOS Claro" width="49%">
</p>

## Panel, dock y widgets

La disposición está en `themes/plasma/layout/org.kde.plasma.desktop-layout.js` y se copia a los dos temas globales. Plasma la ejecuta la primera vez que una cuenta nueva abre sesión (también la sesión live) y cada vez que se aplica un tema global DylanOS con «Disposición del escritorio» marcado.

- **Barra superior:** menú de aplicaciones con el logo de DylanOS, ventana activa, reloj con fecha al centro y bandeja del sistema a la derecha.
- **Dock inferior:** flotante, centrado, del tamaño de su contenido y se aparta cuando una ventana lo tapa. Trae Dolphin, Firefox ESR, Konsole, Discover y Configuración del sistema, más la papelera.
- **Widgets del escritorio:** una columna a la derecha con la tarjeta **DylanOS: hora y sistema** (hora, fecha y anillos de uso de CPU y memoria) y una nota de bienvenida editable (`configs/plasma/notes/dylanos-bienvenida`, copiada a `/etc/skel/.local/share/plasma_notes/`). Las posiciones quedan guardadas para la resolución de la pantalla, así que no se mueven al reiniciar la sesión.

La tarjeta es un widget propio (`themes/plasma/plasmoids/org.dylanos.sistema`, instalado en `/usr/share/plasma/plasmoids/`). Lee los sensores de `ksystemstats` y toma los colores del esquema activo. Se usa en vez de los monitores de sistema de Plasma porque en Plasma 6.3 esos monitores salen vacíos cuando una disposición inicial los crea por script, hasta reiniciar la sesión. También aparece en «Añadir widgets» para ponerla en otro lugar.

<p align="center">
  <img src="assets/escritorio-oscuro.png" alt="Escritorio de DylanOS con el tema oscuro, el menú abierto y Dolphin" width="49%">
  <img src="assets/escritorio-claro.png" alt="Escritorio de DylanOS con el tema claro, el menú abierto y Dolphin" width="49%">
</p>

La pantalla de bloqueo usa siempre el fondo oscuro (`configs/plasma/kscreenlockerrc`), porque su reloj es blanco y no se leería sobre el fondo claro.

Las cuentas que ya existían conservan su disposición; para pasarlas a la de DylanOS, aplica el tema global con «Disposición del escritorio» marcado.

## Fondo de pantalla

Las cuentas nuevas reciben el fondo DylanOS desde la disposición inicial. Para aplicar la imagen oscura a una sesión de Plasma que ya existía:

```bash
dylanos-wallpaper
```

El comando usa el helper `plasma-apply-wallpaperimage`, requiere una sesión gráfica KDE activa y solo modifica la configuración del usuario actual. Consulta [Herramientas](commands.md#dylanos-wallpaper).
