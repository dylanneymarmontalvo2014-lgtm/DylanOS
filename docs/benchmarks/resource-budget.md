# Presupuesto de recursos: medición y línea base

Este documento fija los límites de la especificación Ultra de recursos, explica
cómo medirlos con datos reales y registra la primera línea base obtenida con el
arnés `scripts/benchmarks/resource_benchmark.py`. No sustituye una medición en la
ISO instalada: las cifras de aquí son de procesos nuevos en el host de
desarrollo, con renderizado `offscreen` y backend Quick por software.

## Límites

| Ámbito | RAM | CPU | GPU | Swap | Disco |
|---|---:|---:|---:|---:|---|
| Sistema en reposo (sin apps de usuario) | ≤ 300 MB | ≤ 3 % | ≤ 3 % | 0 MB ideal | casi nulo |
| Aplicación oficial en uso normal | ≤ 200 MB | ≤ 3 % | ≤ 1 % | — | — |
| Interfaz | — | — | — | — | ≥ 60 FPS estables |

Una operación pesada puede superar el límite de forma temporal, pero debe volver
al objetivo al terminar. El arnés incluye el navegador, la consola y la galería
de widgets; una métrica que no pueda medir no se considera aprobada.

Para concretar «actividad de disco cercana a 0», el gate limita a 1 KiB/s el
promedio de lectura y escritura durante la ventana de reposo. Swap distinto de
cero se informa como advertencia, ya que el objetivo está marcado como ideal.

Equivalencias con el ecosistema actual:

- **DylanOS Settings** = DylanOS Configuration (`dylanos-configuration`), el único
  centro de configuración.
- **Files** = DylanOS Explorer (`dylanos-explorer`), el único explorador.
- **DylanOS Updater** = `dylanos-store --mode Update` y el notificador
  `dylanos-store-notifier`, que avisa de actualizaciones.

## Cómo medir

El arnés lee `/proc` directamente: no usa `psutil` ni estima valores.

```bash
# Aplicación: mide el árbol completo del proceso y lo termina al acabar.
python3 scripts/benchmarks/resource_benchmark.py \
  --name configuration --duration 15 --warmup 5 \
  --output benchmark-results/configuration.json \
  -- dylanos-configuration --page system

# Proceso ya abierto: no lo termina.
python3 scripts/benchmarks/resource_benchmark.py \
  --name explorer --duration 15 --warmup 5 --pid "$(pgrep -n dylanos-explorer)"

# Sistema en reposo: úsalo en la sesión real, sin apps de usuario abiertas.
python3 scripts/benchmarks/resource_benchmark.py \
  --mode system --duration 60 --warmup 10 \
  --output benchmark-results/idle.json
```

Cada ejecución escribe JSON y Markdown. El JSON conserva todas las muestras; el
Markdown resume promedio y máximo. El código de salida es `1` solo cuando una
métrica medida supera el límite; `incompleto` (por ejemplo, sin sonda de GPU o de
UI) no se presenta como aprobado.

Métricas que el arnés mide hoy:

- RAM RSS y PSS, swap y memoria usada del sistema.
- CPU por proceso (un núcleo) y normalizada al equipo completo.
- GPU del sistema desde `gpu_busy_percent` (amdgpu) o `nvidia-smi`.
- GPU por proceso desde los contadores `drm-engine-*` de `/proc/<pid>/fdinfo`.
- Bytes leídos y escritos por segundo, y número de procesos del árbol.

Si no existe una fuente real, la métrica queda como **no disponible** con su
motivo. No se rellena con cero.

Pendiente de sonda específica: tiempo de respuesta de UI y FPS/frame pacing.
Requieren una sesión gráfica real y un instrumento dentro de la ventana; el
arnés los marca como no disponibles en lugar de inventarlos.

## Línea base medida (2026-11-26)

Entorno: Intel Core i5-3210M (4 hilos), Linux 6.12.117, Qt 6.8.3 en el host y
6.8.2 en el chroot, `QT_QPA_PLATFORM=offscreen` y `QT_QUICK_BACKEND=software`.
Duración 12–18 s con 5–8 s de calentamiento descartados. Procesos nuevos.

| Aplicación | RAM RSS máx | RAM PSS máx | CPU media (equipo) | CPU máx (equipo) | Estado |
|---|---:|---:|---:|---:|---|
| DylanOS Configuration | 75,9 MiB | 74,2 MiB | 0,00 % | 0,00 % | dentro |
| DylanOS Explorer | 85,5 MiB | 71,7 MiB | 0,00 % | 0,00 % | dentro |
| Calculator | 54,5 MiB | 52,6 MiB | 0,00 % | 0,00 % | dentro |
| DylanOS App Center | 66,1 MiB | 64,3 MiB | 0,03 % | 0,36 % | dentro |
| Spotlight | 78,5 MiB | 66,0 MiB | 0,00 % | 0,00 % | dentro |
| Workspace (inicio) | 83,7 MiB | 70,5 MiB | 0,00 % | 0,00 % | dentro |
| Workspace (monitor) | 92,9 MiB | 79,6 MiB | 0,85 % | 2,84 % | dentro |
| DylanOS Store (binario instalado) | 227,4 MiB | 212,9 MiB | 1,15 % | 1,73 % | **fuera** |
| DylanOS Store (árbol actual) | 201,8 MiB | 185,7 MiB | 0,61 % | 10,44 %* | en el límite |

\* El máximo de CPU del Store es una muestra única durante una rotación del
destacado; la media es 0,61 %. La peor RSS observada en tres ejecuciones
independientes fue 203,4 MiB (mediana 198,6 MiB); detalle en la sección del
Store.

Notas de lectura:

- El arranque de las apps Python alcanza un pico de CPU de un núcleo (hasta 42 %
  en Workspace) mientras carga QML; con calentamiento, la CPU vuelve a ~0 %.
  Ese pico es una operación pesada temporal, no el estado de uso.
- Las cifras `offscreen` no miden GPU ni FPS. Sirven para comparar RAM/CPU entre
  versiones del mismo componente en el mismo entorno, no como certificado de la
  ISO.

## DylanOS Store: medición y desglose

El Store es la única app que se acerca al límite de 200 MiB, así que se mide
aparte, con más repeticiones. Entorno: el mismo chroot del ISO (`work/chroot`),
binario reconstruido del árbol actual y lanzado con `bwrap`; `HOME` y
`XDG_RUNTIME_DIR` temporales, `QT_QPA_PLATFORM=offscreen`,
`QT_QUICK_BACKEND=software`, `/var/lib/flatpak` sobre `tmpfs` y
`http_proxy`/`https_proxy` apuntando a un puerto cerrado.

Ese aislamiento no es cosmético: con el remoto `flathub` presente pero sin
metadatos, libostree aborta la tienda de forma intermitente
(`OSTree:ERROR:...glnx_close_fd: assertion failed: (errno != EBADF)`) al
refrescar AppStream. Es un hallazgo real, no un artefacto del arnés, y sigue sin
corregirse.

| Medición | RSS media | RSS máx | PSS máx | CPU media (equipo) | CPU máx (equipo) |
|---|---:|---:|---:|---:|---:|
| 3 ejecuciones de 12 s (`--view home`) | — | 198,6 MiB (mediana) | — | — | — |
| Arnés, 15 s tras 5 s de calentamiento | 201,8 MiB | 201,8 MiB | 185,7 MiB | 0,61 % | 10,44 % |

Las tres ejecuciones dan 200.120, 208.256 y 203.336 KiB de RSS máximo: la
dispersión entre arranques es de ±5 MiB, así que una sola medida no decide nada.
La mediana (198,6 MiB) queda 1,4 MiB por debajo del límite y la peor ejecución
(203,4 MiB) lo supera; la tienda está **en el límite**, no holgada. El arnés
marca `fail` porque su máximo (201,8 MiB) supera los 204.800 KiB, y es correcto
que lo haga.

Otros datos del mismo binario:

- Swap 0 KiB, un solo proceso y ningún hijo durante toda la ventana.
- Disco 0 B/s en la meseta: el catálogo ya está en memoria y no hay sondeos.
- La meseta de RSS se alcanza a los ~4 s (203.312 KiB estables de 4,0 a 9,5 s).
- CPU en reposo real: 0 ticks entre los segundos 4 y 15 con la vista de ajustes
  (sin rotación del destacado). En la portada, cada rotación del destacado
  (cada 7 s) consume ~0,26 s de CPU y el arranque completo ~3,5 s de CPU. Ese
  pico es una operación temporal; la media se queda en 0,61 % del equipo.
- GPU, latencia de UI y FPS: no disponibles (sin sesión gráfica real). No se
  sustituyen por cero.

### Efecto de la descripción diferida (A/B intercalado)

La lista del catálogo ya no retiene la descripción larga de las ~2.600 apps: se
pide al backend la primera vez que se abre una ficha (`longDesc()`), y la
búsqueda sigue encontrando coincidencias porque `AppFilterModel` consulta
`longDesc()` al puntuar. Ocho pares intercalados `eager`/`lazy` del mismo árbol:

| Variante | RSS máximo, mediana de 8 | RSS máximo, peor caso |
|---|---:|---:|
| Descripción en memoria (`eager`) | 200,8 MiB | 210,8 MiB |
| Descripción diferida (`lazy`) | 199,0 MiB | 202,2 MiB |

La mejora es de ~1,8 MiB de mediana: real, pero pequeña frente al total. El
grueso del consumo está en el catálogo completo de apps, los iconos y el heap de
Qt, no en las descripciones. El desglose por `smaps` del binario instalado (el
de 227,4 MiB) repartía el consumo en ~69 MiB de heap, ~46 MiB anónimos, ~18 MiB
de iconos Breeze y ~9 MiB del catálogo AppStream de la locale.

Se probó también quitar `layer.enabled` del `Loader` de la página del Store:
ahorra ~4 MiB, pero cambia el 1,8 % de los píxeles (degradados y antialiasing).
No se adoptó: la fidelidad visual manda.

### Hallazgos del Store (no corregidos en esta revisión)

1. **Catálogo completo al arrancar.** Las ~2.600 apps se cargan al inicio para
   que Buscar y Explorar tengan el modelo completo. Es la mayor palanca que
   queda para bajar de 200 MiB; exige carga por páginas o bajo demanda y una
   revisión de la búsqueda.
2. **Valoraciones ODRS descargadas y no mostradas.** `OdrsReviewsBackend`
   pide `/ratings` al construir el backend de PackageKit, pero la UI del Store
   no muestra valoraciones. Es una petición de red y una caché que no se usan.
3. **Contraste del destacado en modo claro.** El texto del héroe usa
   `Colors.fg` sobre una tarjeta oscura; en modo claro queda por debajo de un
   contraste cómodo. Pendiente de decisión de diseño.
4. **libostree aborta con un remoto sin metadatos** (descrito arriba). El
   aislamiento de la medición lo evita; la app sigue expuesta en un sistema con
   `flathub` a medio refrescar.

## Acciones aplicadas en esta revisión

- `dylanos-explorer`: la lista de dispositivos ya no se sondea cada 10 s.
  `KFilePlacesModel` avisa de altas, bajas y cambios; el temporizador queda solo
  para el espacio libre, que no tiene señal, y pasa a 60 s.
- `dylanos-configuration`: abrir un módulo KCM ya no bloquea el hilo de UI hasta
  4 s. La comprobación de candidatos es asíncrona y conserva el mismo contrato
  (`actionFailed` si ninguno sirve).
- `dylanos-configuration`: se corrigió una declaración fuera de ámbito de
  `LoginManagerService` en `main.cpp` que impedía compilar la app.
- `dylanos-store`: se corrigió `Colors.qml`, que declaraba `SystemPalette` como
  hijo de un `QtObject` raíz. El árbol compilaba, pero la tienda no arrancaba
  (error al cargar el singleton). Ahora es una propiedad `readonly`.
- `dylanos-store`: la descripción larga del catálogo se pide al abrir la ficha
  (`AppItem::longDesc()` + `PackageBackend::resourceLongDescription()`), en vez
  de retenerla para las ~2.600 apps. La búsqueda la consulta al puntuar, así que
  sigue encontrando coincidencias. Medido: −1,8 MiB de mediana.
- `dylanos-store`: la ficha y la página de actualizaciones dependen de
  `Store.shelfVersion`, así que abrirlas por enlace directo antes de cargar el
  catálogo ya no deja la vista vacía.
- `dylanos-store`: la descripción larga se muestra como texto enriquecido
  (`Text.RichText`); antes se veían las etiquetas `<p>` de AppStream.
- Arnés de medición completo: CLI, GPU de sistema y por proceso, modo `--pid`,
  JSON/Markdown y 22 pruebas unitarias.

## Medición en la ISO live (2026-12-11)

ISO `DylanOS-1.1.0-pre-beta-amd64` construida desde la rama `development`, con
la sesión X11 por defecto (`plasmax11.desktop`), arrancada en QEMU/KVM con 4
vCPU y 4 GB, pantalla virtual de 75 Hz, `virtio-gpu` y renderizado por software
(`llvmpipe`). La sonda `scripts/benchmarks/session_benchmark.py` mide dentro de
la sesión real: no hay `offscreen` ni `QT_QUICK_BACKEND=software` forzado.

> La ISO de esta medición usa squashfs sin comprimir y un pseudo-archivo de
> `mksquashfs` para corregir el dueño de `/home/dylan`, porque el build se hizo
> sin root en un espacio de nombres de usuario. El contenido es el mismo que el
> de una ISO normal; solo cambia el empaquetado, así que el tamaño del archivo
> (2.754.707.456 B) no se compara con una release.

### Sistema en reposo

120 s de ventana tras asentar el escritorio, sin aplicaciones de usuario.

| Métrica | Media | Máximo | Contrato |
|---|---:|---:|---|
| RAM usada (KiB) | 1.240.842 | 1.293.980 | ≤ 300 MB → **fail** |
| CPU equipo completo (%) | 4,981 | 29,048 | ≤ 3 % → **fail** |
| Swap | 0 | 0 | pass |
| Disco leído/escrito | 0 B/s | 0 B/s | pass |
| GPU | — | — | unknown (sin contador en QEMU) |

La RAM «usada» es `MemTotal − MemAvailable`, la lectura que ve el usuario. El
PSS sumado de los 35 procesos es **884,2 MiB** y el RSS sumado 2.072,1 MiB (el
RSS cuenta varias veces las páginas compartidas). Ambas cifras superan el
límite de 300 MB por un factor de ~3–4.

El máximo de CPU (29 %) es un transitorio de la ventana; la meseta medida con
muestras de 10 s fue ≈3,4 % del equipo (plasmashell ~10 % de un núcleo, kwin
~1,4 %). Ese valor ya está por encima del 3 % y, además, es con renderizado por
software: una GPU real reduce el coste de composición, no lo garantiza.

### Memoria por proceso (PSS)

| Proceso | PSS (MiB) | RSS (MiB) |
|---|---:|---:|
| `plasmashell` | 338,5 | 463,0 |
| `kwin_x11` | 167,3 | 281,3 |
| `kded6` | 60,6 | 158,7 |
| `ksmserver` | 52,3 | 141,2 |
| `dylanos-store-notifier` | 42,0 | 135,1 |
| `xdg-desktop-portal-kde` | 34,0 | 123,5 |
| `dylanos-reveal-daemon` | 33,0 | 119,8 |
| `kaccess` | 32,7 | 122,2 |
| `org_kde_powerdevil` | 13,7 | 57,9 |
| `startplasma-x11` | 10,7 | 47,0 |
| `kactivitymanagerd` | 8,8 | 43,6 |
| `kglobalacceld` | 8,6 | 41,1 |
| `ksystemstats` | 7,7 | 33,9 |
| `obexd` | 7,8 | 18,3 |
| `wireplumber` | 6,8 | 15,5 |
| `xdg-desktop-portal` | 5,8 | 19,4 |

Solo `plasmashell` + `kwin_x11` suman **505,8 MiB de PSS: más que el
presupuesto completo del sistema**. Ninguna optimización de aplicaciones puede
compensarlo; para acercarse a 300 MB habría que abandonar el escritorio Plasma
completo, lo que contradice la identidad de DylanOS.

### Aplicaciones oficiales

Medición de 12 s con 5–6 s de calentamiento, lanzando cada app en la sesión
real y midiendo su árbol de procesos. `RAM` es el RSS máximo del árbol; `PSS`
es la parte privada más la proporción de páginas compartidas.

| App | RAM RSS máx (MiB) | PSS máx (MiB) | CPU media (equipo) | Contrato RSS |
|---|---:|---:|---:|---|
| Configuration | 141,2 | 42,4 | 0,00 % | dentro |
| Calculator | 161,1 | 64,8 | 0,00 % | dentro |
| App Center | 173,2 | 68,4 | 2,50 % | dentro |
| Explorer | 211,5 | 90,4 | 0,00 % | **fuera** (RSS) |
| Workspace | 215,2 | 104,6 | 0,00 % | **fuera** (RSS) |
| Spotlight | 216,9 | 107,6 | 2,46 % | **fuera** (RSS) |
| Process | 218,8 | 107,9 | 0,00 %* | **fuera** (RSS) |
| Store | 445,6 | 322,4 | 33,6 %† | **fuera** |

\* Process se midió a 64,4 % de CPU con el pulso del pie de estado; el pulso se
eliminó y la medición posterior está en la sección de correcciones.
† La CPU del Store incluye la carga del catálogo y la rotación del destacado.

Lectura honesta de esta tabla:

- Las apps Python (Explorer, Workspace, Spotlight, Process) superan los 200 MiB
  de **RSS** porque cada proceso nuevo vuelve a mapear PySide6/Qt: ~110 MiB son
  páginas compartidas que el RSS cuenta enteras en cada app. Su **PSS** (coste
  marginal real) queda en 90–108 MiB. Con el contrato tal como está escrito
  (RAM), fallan; con PSS, pasan. El arnés mantiene RSS para no cambiar la regla
  después de medir, y este documento registra ambas cifras para que la decisión
  sea explícita.
- El Store es el único que falla por ambos lados: 322,4 MiB de PSS y 445,6 de
  RSS con el catálogo AppStream real de la ISO. Es la palanca de aplicación más
  grande y sigue pendiente (carga por páginas).
- GPU por proceso: no disponible. QEMU no expone `gpu_busy_percent` ni
  contadores `drm-engine-*`; no se sustituye por cero.

### Interfaz

Sonda dentro de la ventana durante 20 s:

| Métrica | Valor |
|---|---:|
| FPS medios | 78,05 |
| Fotogramas perdidos (jank) | 0,31 % |
| p95 de fotograma | 15,39 ms |
| p95 de presentación | 8,46 ms |
| p95 del bucle de eventos | 0,27 ms |

El frame pacing es estable y la latencia del hilo de UI es baja, pero la cifra
sale de `llvmpipe` en una pantalla virtual: certifica que la UI no bloquea, no
que una GPU concreta mantenga 60 FPS. GPU sigue sin medirse.

### Correcciones aplicadas a partir de esta medición

- **Orbita (plasmoid del reloj):** el `Behavior on sweepAngle` de cada arco
  repintaba la escena completa a la frecuencia del compositor; `plasmashell`
  pasaba de ~105 % a ~7 % de un núcleo al quitarlo y cuantizar el valor de los
  sensores. El escritorio ocioso bajó de ~30 % a ~3,4 % del equipo.
- **DylanOS Process:** el pulso infinito del pie de estado obligaba a repintar
  todo el fotograma; con el pulso la app gastaba ~265 % de un núcleo en reposo.
  Se eliminó la animación; el coste queda en los refrescos de 1,4 s.
- **Explorer y Process:** `SystemPalette` declarado como hijo de un `QtObject`
  no compila en Qt 6.8; el Explorer no abría en la ISO. Ahora es una propiedad
  `readonly property SystemPalette …`, igual que en el Store.
- **kwin-x11:** la sesión X11 arrancaba sin gestor de ventanas porque
  `--no-install-recommends` no traía `kwin-x11`. Añadido a la lista de paquetes.
- **stage.py:** la ISO se quedaba sin `/etc/shadow` y ningún inicio de sesión
  PAM podía funcionar (el autologin lo ocultaba). Ahora se crea uno mínimo si
  falta.

### Palancas pendientes, por impacto medido

1. **`plasmashell` (338,5 MiB PSS).** El layout Orbita y los widgets son el
   grueso. Quitar widgets ahorra memoria, pero el shell base ya supera el
   presupuesto; no hay recorte que lo acerque a 300 MB.
2. **Store (322,4 MiB PSS).** Cargar el catálogo por páginas o bajo demanda. Es
   la única app que se puede bajar de 200 MiB sin tocar el escritorio.
3. **`kwin_x11` (167,3 MiB).** Compositor; necesario. Sustituirlo o desactivar
   composición rompe Crimson Glass.
4. **`dylanos-store-notifier` (42,0 MiB).** Comprueba actualizaciones y vive
   residente. Pasarlo a un `systemd --user` timer de una sola ejecución lo
   elimina del reposo.
5. **`dylanos-reveal-daemon` (33,0 MiB).** Podría ser un `oneshot` al inicio más
   el efecto de KWin, sin proceso permanente.
6. **Widgets de escritorio.** Cada widget QML añade objetos y bindings a
   `plasmashell`; el layout por defecto debería quedarse en lo esencial.

## Lo que falta para cerrar la especificación

1. ~~Medir el sistema en reposo en la ISO instalada~~ — hecho el 2026-12-11.
   Resultado: **el límite de 300 MB no es alcanzable con Plasma 6**; el detalle
   está en la sección anterior.
2. ~~Añadir una sonda de latencia del bucle de eventos y de frame pacing~~
   — hecho (`scripts/benchmarks/ui_probe.py` y `--ui-json` del arnés).
3. Bajar el Store por debajo de 200 MiB de forma sostenida: en la ISO, con el
   catálogo real, está en 322,4 MiB de PSS. La palanca es la carga por páginas.
4. Medir GPU y FPS en hardware con aceleración real: QEMU no expone contadores
   de GPU y `llvmpipe` no representa el coste de composición de una GPU.
5. Decidir si el contrato de RAM de aplicaciones se define sobre PSS (coste
   marginal) o sobre RSS (suma con bibliotecas compartidas). Hoy el arnés usa
   RSS y las apps Python fallan por las páginas compartidas de PySide6.

## GitHub Actions

`Performance` ejecuta las pruebas del contrato en GitHub-hosted runners al
actualizar `development` o abrir un PR. La medición completa se inicia
manualmente con `workflow_dispatch` en un runner self-hosted de DylanOS con la
etiqueta `dylanos-performance`, conectado a una sesión gráfica real y con
contadores de GPU disponibles. El runner debe tener instaladas las aplicaciones
oficiales y `python3` con PySide6. No se usa QEMU ni `offscreen` para certificar
estas métricas: ambos falsearían o dejarían incompletos GPU, reposo y FPS.

El job de rendimiento falla si un límite se excede, si falta una aplicación o
si falta una sonda requerida. Publica el JSON y Markdown aun cuando la
medición no apruebe los límites. Los resultados históricos de esta página son
líneas base, no una indicación de que el sistema actual ya cumpla el contrato.
