# Especificación del escritorio (render de referencia)

Fuente de verdad: `docs/assets/desktop-render.jpg` (1920 × 1080, JPEG). Todas las
medidas están en píxeles de ese lienzo, origen arriba a la izquierda. Se midieron
por muestreo de píxeles; lo marcado como **estimado** no tiene un borde nítido en
el JPEG (compresión, antialiasing o desenfoque) y lleva un margen de ±2 px o más.

Equivalencias con los nombres de la tarea:

- «Barra de tareas» = la capa redondeada inferior (dock `com.dylanos.dock`).
- «Dock superior» = la barra superior continua (panel `top`).
- «Accesos directos» = columna izquierda del escritorio.
- «Widgets» = columna derecha de tarjetas `com.dylanos.widgets.*`.

## 1. Barra superior («dock superior»)

| Propiedad | Valor |
|---|---|
| Caja | x 0, y 0, ancho 1920, alto 26 (filas 0–25) |
| Borde superior | fila 0, gris translúcido `rgb(71,61,62)` |
| Relleno | degradado vertical oscuro con tinte carmesí: `rgb(35,14,19)` arriba → `rgb(19,13,15)` al centro → `rgb(29,13,16)` abajo |
| Borde inferior | fila 25, filo carmesí `rgb(95,13,36)` |
| Radio | 0 (barra continua, a sangre) |
| Opacidad / desenfoque | **estimado**: casi opaca sobre fondo negro; no se distingue desenfoque en el render |
| Sombra | ninguna visible |

Elementos (orden de izquierda a derecha):

| # | Elemento | x (centro aprox.) | Detalle |
|---|---|---|---|
| 1 | Logo DylanOS (menú de aplicaciones) | 22 | icono «D» carmesí, ~16 px (**estimado**) |
| 2 | «DylanOS» | 43–97 | Inter Bold ~13 px, blanco |
| 3 | «Atajos ⌄» | 114–166 | Inter Medium ~13 px, blanco; flecha gris |
| 4 | Fecha y hora | centro 960 | «Sáb, 26 de Dic · 10:56», Inter SemiBold ~13 px, blanco |
| 5 | Batería | 1749 | icono monocromo blanco ~16 px |
| 6 | Bluetooth | 1779 | ídem |
| 7 | Wi‑Fi | 1808 | ídem |
| 8 | Volumen | 1839 | ídem |
| 9 | Notificaciones (campana) | 1869 | ídem |
| 10 | Centro de control (deslizadores) | 1899 | ídem |

Separación entre iconos de la bandeja: ~30 px. Margen derecho: ~13 px (**estimado**).

## 2. Dock inferior («barra de tareas»)

| Propiedad | Valor |
|---|---|
| Caja (borde exterior) | x 508, y 962, ancho 903, alto 112 (x 508–1410, y 962–1073) |
| Centro horizontal | 959 (centrado en pantalla) |
| Margen inferior | 6 px hasta el borde de la pantalla |
| Radio | ~20–22 px (**estimado**: el borde superior empieza a ser recto en x 528) |
| Borde | 1 px blanco translúcido: `rgb(59–111,…)` según el fondo → ≈ blanco al 25–35 % |
| Relleno | cristal oscuro translúcido: el fondo carmesí se ve atenuado (rojo 164 fuera → 107 dentro ⇒ transmite ~65 %) |
| Desenfoque | sí, del compositor: las nubes y el reflejo se ven suavizados dentro de la caja (**estimado**, radio no medible) |
| Línea especular | 1 px claro bajo el borde superior (y 962–963), **estimado** |
| Sombra | no visible |

Iconos (en este orden, todos ~56 px, centro vertical y ≈ 1027 — **estimado**):

| # | App | x centro |
|---|---|---|
| 1 | DylanOS Explorer (carpeta roja) | 577 |
| 2 | Firefox ESR | 670 |
| 3 | Visual Studio Code | 763 |
| 4 | DylanOS Console | 856 |
| 5 | DylanOS Browser («D» rojo/negro) | 949 |
| 6 | DylanOS Store (candado «D») | 1042 |
| 7 | DylanOS Configuration | 1135 |
| 8 | Calculadora | 1228 |
| — | Separador vertical 1 px gris | 1284 |
| 9 | Papelera | 1342 |

Paso entre iconos: 93 px. Sin puntos de «abierto» visibles (ninguna app abierta).

## 3. Accesos directos (columna izquierda)

Columna centrada en x ≈ 104. Etiquetas Noto Sans/Inter ~15 px, blancas, con
sombra oscura suave; dos líneas cuando no caben.

| # | Acceso | Icono (caja aprox.) | Etiqueta |
|---|---|---|---|
| 1 | Carpeta personal | x 71–137, y 52–104 (carpeta roja con casa) | «Carpeta / personal», y 123–159 |
| 2 | Papelera | x 77–131, y 168–230 | «Papelera», y 243–257 |
| 3 | Tienda DylanOS | x 68–139, y 283–352 (tesela oscura redondeada) | «Tienda / DylanOS», y 363–398 |
| 4 | Configuración | x 70–138, y 405–470 | «Configuración», y 483–497 |

Paso vertical entre accesos: ~118 px (**estimado**). Sin fondo ni selección.

## 4. Widgets (columna derecha)

Las tres tarjetas comparten: x 1520–1899 (ancho 380), margen derecho 20 px,
radio ~18–20 px (**estimado**), borde 1 px gris translúcido `rgb(~100,78,78)`,
relleno oscuro con tinte carmesí que transmite ~50 % del fondo (≈ opacidad 0,55),
línea especular interior 12 px bajo el borde superior, desenfoque del compositor
(**estimado**), sin sombra visible.

| Tarjeta | y | alto | Contenido |
|---|---|---|---|
| Información (`widgets.info`) | 58–298 | 241 | Logo «D» ~44 px; «DylanOS» Inter Bold ~28 px; «Vista previa · Debian 13» gris ~14 px; separador; 4 filas con icono carmesí: Base, Kernel, Entorno, Tiempo activo (~16 px) |
| Rendimiento (`widgets.resources`) | 313–487 | 175 | Icono barras + «Rendimiento» Bold ~18 px; tres anillos (CPU, GPU, RAM) Ø ~90 px con valor ~20 px y etiqueta gris ~15 px |
| Música (`widgets.media`) | 502–641 | 140 | Carátula 110×110 con logo; «Sin reproducción» Bold ~20 px; «Disfruta tu música» ~14 px; anterior / reproducir / siguiente |

Separación entre tarjetas: 14 px. Primera tarjeta a 58 px del borde superior
(32 px bajo la barra).

Datos variables (no forman parte de la comparación geométrica): fecha y hora,
porcentajes de CPU/RAM, kernel, versión de Debian y tiempo activo. El render se
generó en modo vista previa sobre el equipo anfitrión (XFCE, kernel
`6.12.117+deb13-amd64`, de ahí «Vista previa · Debian 13» y «Entorno: XFCE»). En
DylanOS instalado el widget muestra los datos reales del sistema (KDE Plasma, el
kernel de la ISO, sin el rótulo «Vista previa»).

## 5. Fondo

`DylanOS-Dark.png` (luna roja sobre montañas y lago), escalado a 1920×1080.

## 6. Resultado medido (ISO final instalada en QEMU, usuario nuevo)

ISO compilada desde el repo con `DYLANOS_KERNEL=debian`, instalada con el
instalador oficial en un qcow2 nuevo y arrancada desde el disco con
virtio-gpu + OpenGL (virgl) a 1920 × 1080. Sesión de `dylanos_user`, raíz en
`/dev/vda3` (ext4), KWin con OpenGL sobre virgl y efecto blur cargado. Las
mismas posiciones se conservan tras reiniciar.

| Elemento | Render | DylanOS | Diferencia |
|---|---|---|---|
| Barra superior | alto 26, filo en fila 25 | alto 26, filo en fila 25 | 0 |
| Logo / «DylanOS» / «Atajos» | x 16–29 / 44–96 / 114–151 | x 15–29 / 44–96 / 115–151 | ≤ 1 px |
| Bandeja (centros) | 1748,5 · 1808,5 · 1838,5 · 1869 · 1898,5 | 1747,5 · 1807 · 1835,5 · 1867,5 · 1898,5 | ≤ 1,5 px (volumen 3 px, glifo distinto) |
| Dock | x 508–1410, y 962–1073 | x 509–1409, y 962–1073 | ≤ 1 px |
| Iconos del dock (centros) | 576 · 670 · 763 · 856 … | 574 · 668 · 761 · 854 … | ≤ 2 px |
| Accesos (filas de icono y etiquetas) | 53 · 123 · 144 · 243 · 297 | 53 · 122 · 143 · 242 · 297 | ≤ 1 px |
| Tarjetas | x 1520–1899, y 58 / 313 / 502 | x 1520–1899, y 58 / 313 / 502 | ≤ 1 px |

Diferencias que quedan (ver capturas/99-comparacion.png):

- Datos reales del sistema en la tarjeta de información y en los anillos
  (kernel, KDE, versión, tiempo activo, CPU/RAM) y fecha/hora.
- Bandeja: red cableada y Bluetooth atenuado porque la VM no tiene Wi-Fi ni
  adaptador Bluetooth; los glifos de la bandeja se pintan a 22 px y en la
  referencia parecen de ~16 px.
- Música: ⏮ y ⏭ salen como glifo ausente; ninguna fuente de la ISO tiene
  U+23EE/U+23ED (en el equipo del render las aportan `fonts-symbola` y
  `fonts-noto-core`).

## 7. Ajustes pedidos después de la validación

Cambios solicitados sobre la referencia (se apartan del render a propósito):

- Barra superior sin el botón «Atajos»: solo el nombre de la app activa.
- `fonts-symbola` en la ISO: el widget de música muestra ⏮ y ⏭.
- Escala por resolución: con `s = min(ancho/1920, alto/1080)` (entre 0,4 y 2)
  la barra superior mide `max(20, 26·s)`, el dock `112·s` (iconos, espaciado y
  relleno a escala) y los accesos y tarjetas usan las geometrías del render
  multiplicadas por `s`. A 1920 × 1080 todo coincide con la tabla anterior.
  Captura a 1366 × 768: `capturas/06-escala-1366x768.png`.
- Vidrio más transparente: relleno del dock 0,43 → 0,34 y de la barra
  superior 0,42 → 0,29 (Crimson Glass: transparencia 90/100 y vidrio del dock
  ×0,50).
- Dock 4 px más abajo: queda a 2 px del borde inferior (y 966–1077 a
  1920 × 1080). Captura: `capturas/05-ajustes-1920x1080.png`.
