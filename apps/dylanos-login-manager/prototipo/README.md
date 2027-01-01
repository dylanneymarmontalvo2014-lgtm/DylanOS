# DylanOS — Prototipo Login Manager / Lock Screen

Paquete autocontenido (HTML + CSS + JS vanilla, sin dependencias de build) del prototipo visual
del lock screen de DylanOS, diseñado con el sistema **Crimson Glass**. Pensado para que otro
modelo/IA (o cualquier desarrollador) pueda abrirlo directamente en el navegador e implementarlo
sin depender de ninguna herramienta propietaria.

## Cómo verlo

Abre `index.html` en un navegador (doble clic, o `python3 -m http.server` en esta carpeta y entrar
a `http://localhost:8000`). No requiere npm, build ni servidor especial — es HTML/CSS/JS plano.

## Estructura del paquete

```
dylanos-export/
├── index.html        → Marcado completo de la pantalla (estructura + estilos inline/<style>)
├── script.js          → Toda la lógica interactiva + los datos simulados (ver abajo)
├── assets/
│   ├── logo.png        → Logo real de DylanOS (marca, esquina superior izquierda)
│   └── wallpaper.png    → Fondo de pantalla (luna roja sobre montañas) usado en el diseño actual
└── README.md          → Este archivo
```

No hay `.dc.html`, `support.js`, `DCLogic` ni ninguna sintaxis `{{hole}}` / `<sc-if>` / `<sc-for>`:
todo eso era propio de la herramienta de diseño donde se prototipó (Claude Artifacts, tipo
"Design"), y fue traducido a HTML/CSS/JS estándar para que sea portable.

## Qué es dato simulado (reemplazar por datos reales)

Todo el contenido variable vive en **un solo lugar**: el objeto `DATA` al inicio de `script.js`.
No hay que tocar `index.html` para cambiar textos — basta con editar ese objeto:

| Campo | Qué representa |
|---|---|
| `username` | Nombre del usuario que inicia sesión |
| `password` | Contraseña esperada para desbloquear (demo; en producción esto NO debe vivir en JS de cliente — ver sección "Seguridad" abajo) |
| `avatarUrl` | Si el usuario tiene foto de perfil real, poner la ruta aquí (ver nota de avatar abajo) |
| `timeHour`, `timeMinute`, `timeAmPm`, `dateText`, `clockTimeText` | Reloj grande central y reloj pequeño de la barra superior — deben alimentarse de la hora real del sistema (`Date()` o equivalente nativo) |
| `batteryPercent`, `storageFree` | Estado real de batería/almacenamiento del sistema |
| `weatherTemp`, `weatherCondition`, `forecast` | Clima — vendría de un servicio/API de clima |
| `eventTitle`, `eventTime` | Próximo evento de calendario |
| `trackTitle`, `trackArtist` | Metadatos de reproducción multimedia actual |
| `calendarMonth`, `weekdays`, `calendarDays`, `calendarTodayIndex` | Grilla de calendario del mes |
| `reminders` | Lista de pendientes/recordatorios |

El avatar: por defecto se muestra un ícono de silueta (SVG). Si hay foto real, en `index.html`
dentro de `#groupLogin` reemplazar el `<svg>` de silueta por:
```html
<img class="cancel-invert" src="assets/avatar.png" style="width:100%;height:100%;object-fit:cover;">
```
(la clase `cancel-invert` es necesaria para que la foto no se vea "en negativo" cuando el usuario
activa el modo claro — ver sección de temas).

## Comportamiento interactivo implementado

Todo en `script.js`, sin frameworks:

- **Paneles emergentes de la barra de estado** (Wi-Fi, Bluetooth, Pantalla, Batería): cada botón
  abre/cierra su propio popover de vidrio (glassmorphism); hay una capa `overlay-click` invisible
  que cierra el panel abierto al hacer clic fuera.
- **Tema oscuro/claro**: el botón "Atajos → Modo oscuro/claro" alterna una clase `.light` en el
  contenedor raíz (`#themeRoot`) que aplica `filter: invert(1) hue-rotate(180deg)` a toda la
  escena. Esto invierte todos los colores sin tener que duplicar la hoja de estilos para un tema
  claro completo. Las imágenes reales (logo, fondo de pantalla, avatar) llevan la clase
  `cancel-invert`, que les aplica el mismo filtro invertido *sobre sí mismas*, cancelando el
  efecto para que no se vean en negativo.
- **Atajos "No molestar", "Wi-Fi", "Bluetooth"**: cada chip cambia de estado (clase `is-open`)
  de forma independiente al hacer clic — son toggles visuales simples, no afectan el panel emergente
  de arriba (son atajos rápidos, distintos de los íconos de la barra de estado).
- **Campo de contraseña**: al escribir y presionar Enter (o el botón de flecha), compara contra
  `DATA.password`. Si es incorrecta: limpia el campo, marca el borde en rojo (clase `.is-error`),
  muestra el texto "Contraseña incorrecta" y dispara una animación de sacudida (`shake`) en el
  contenedor del campo. Si es correcta: cambia el texto de la burbuja "Bloqueado" a "Desbloqueado".

### Seguridad (nota para la implementación real)

Este prototipo compara la contraseña en JS del lado del cliente solo para fines de demostración
visual. En una implementación real (p. ej. como tema de SDDM/greeter en QML, o como lock screen
nativo de KDE Plasma), la validación de contraseña **debe** hacerse contra PAM/el sistema de
autenticación del SO, nunca comparando strings en el frontend.

## Paleta de colores — DylanOS Crimson Glass (oficial)

Todos los colores del archivo ya están normalizados a esta paleta exacta (variables CSS en
`:root` dentro de `index.html`):

| Token | Hex | Uso |
|---|---|---|
| `--crimson` | `#DC143C` | Acento de marca único: iconos activos, bordes de foco, barra de progreso, textos destacados, botón de desbloqueo |
| `--black` | `#0A0A0A` | Fondo base, texto sobre superficies claras en modo invertido |
| `--white` | `#FFFFFF` | Texto principal, íconos |
| `--gray` | `#1A1A1A` | Fondo de superficies secundarias (fallback de avatar, etc.) |
| `--light-gray` | `#B3B3B3` | Texto secundario / elementos deshabilitados en algunos íconos |

El degradado "metálico" de los dígitos del reloj (`.clock-digit` / `.clock-colon`) es un efecto
decorativo de texto cromado (escala de grises con `background-clip:text`) y se dejó fuera de la
paleta de marca a propósito — es un tratamiento tipográfico, no un color de marca.

Los paneles de vidrio (`.glass-panel`) usan `rgba(26,26,26, …)` / `rgba(10,10,10, …)` (derivados
de `--gray` y `--black`) con `backdrop-filter: blur()` para el efecto de vidrio esmerilado —
característica central del sistema "Crimson Glass".

## Layout / estructura visual

- **Barra superior**: marca (logo + "DylanOS") a la izquierda; cluster de estado (Wi-Fi,
  Bluetooth, pantalla, batería, reloj pequeño) a la derecha.
- **Columna izquierda** (370px): tarjetas de Clima, Próximo evento, En reproducción, Sistema.
- **Columna central** (420px, altura completa): dos grupos independientes, anclados arriba y
  abajo con `justify-content:space-between` (no usan márgenes fijos, por eso no se desarman si se
  cambia el contenido):
  - `#groupClock` (arriba): burbuja "Bloqueado", AM/PM, reloj grande, fecha.
  - `#groupLogin` (abajo): avatar, nombre de usuario, texto de ayuda, campo de contraseña.
- **Columna derecha** (370px): Calendario, Recordatorios, Atajos.
- **Fondo**: imagen de fondo (`assets/wallpaper.png`) + capa de scrim con degradado para
  legibilidad + resplandor carmesí inferior decorativo.

## Fuente tipográfica

`Inter` (pesos 400–900), cargada vía Google Fonts (`@import` en el `<style>`). Si la implementación
final no debe depender de Google Fonts (p. ej. para funcionar sin red, como suele requerirse en un
greeter/lock screen de sistema), empaquetar `Inter` localmente como fuente estática.

## Siguientes pasos sugeridos para la implementación real

1. Si el destino es un tema de **SDDM/KDE Plasma** (QML), reimplementar esta estructura con
   `Item`/`Rectangle`/`Image`/`TextInput` de QML, usando los mismos tokens de color y el mismo
   layout de tres columnas. El popover y el shake se pueden lograr con `NumberAnimation` /
   `SequentialAnimation` de QtQuick.
2. Conectar los campos de `DATA` a fuentes reales: hora del sistema, `UPower` (batería),
   un servicio de clima, el calendario real del usuario, el reproductor multimedia activo (MPRIS),
   etc.
3. Mantener la validación de contraseña fuera del frontend (PAM).
