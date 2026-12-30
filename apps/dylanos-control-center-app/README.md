# Centro de Control de DylanOS (app nativa)

Emergente que abre el icono del centro de control de la barra superior
(plasmoid `com.dylanos.controlcenter`). Rediseño Crimson Glass a partir de la
referencia de `prototipos/` (opción A).

Misma arquitectura que [DylanOS Welcome](../dylanos-welcome/README.md): la
interfaz es **React** (TypeScript) ejecutado en el motor JavaScript de Qt
(`QJSEngine`); un reconciliador propio la convierte en un árbol de nodos que el
`SceneWidget` de Welcome maqueta y pinta con `QPainter`. **No hay navegador.**
Los datos y las acciones reales los aporta un núcleo **Rust** sin dependencias.

```
apps/dylanos-control-center-app/
├── core/        Núcleo Rust (staticlib): wifi, bluetooth, audio, display, media, focus, system
├── shell/       Contenedor Qt: emergente de instancia única, QJSEngine, layer-shell y blur
├── ui/          React + TypeScript: host/ (reconciler y primitivas), panels/, components/, state/
├── prototipos/  Maquetas HTML/React con datos simulados (no se instalan)
├── assets/      Icono org.dylanos.controlcenter
└── org.dylanos.controlcenter.desktop
```

El renderizador **no se duplica**: CMake compila `apps/dylanos-welcome/shell/`
(`DYLANOS_RENDERER_DIR`). Para este panel se le añadieron el evento `onDrag`
(deslizadores), el relleno sólido de iconos (`fill`) y `preferredSize()`.

## Qué es real

| Control | Origen |
|---|---|
| Wi-Fi | `nmcli radio wifi`, `nmcli device wifi list --rescan no`; conectar con `nmcli connection up` o `nmcli device wifi connect` (el agente de Plasma pide la contraseña) |
| Bluetooth | `bluetoothctl show`, `devices Paired`, `info` (batería), `power`, `connect`/`disconnect` |
| KDE Connect | `kdeconnect-cli -a --name-only` (activo si hay dispositivos); abre `kdeconnect-app` |
| Mosaico | Atajo «Edit Tiles» de KWin por D-Bus (`busctl`), el mismo que Meta+T |
| Proyectar | DylanOS Configuration → Pantalla |
| Reproducción | MPRIS con `playerctl` (título, artista, carátula local, anterior/pausa/siguiente) |
| No molestar | `[DoNotDisturb] Until` en `plasmanotifyrc` con `kwriteconfig6 --notify` (1 h, 4 h, hasta mañana a las 8:00, desactivar) |
| Pantalla | PowerDevil (`org.kde.Solid.PowerManagement` por `busctl`) o `brightnessctl` |
| Sonido | `pactl`: volumen, silencio, salida predeterminada y micrófono |
| Modo oscuro | `kdeglobals` y `plasma-apply-colorscheme DylanOSDark/DylanOSLight` |
| Calculadora, Pomodoro, Captura | `dylanos-calculator`, `plasmawindowed com.dylanos.widgets.pomodoro`, `spectacle --region` |
| Configuración rápida | `dylanos-configuration` (y sus páginas network/bluetooth/sound/display/notifications) |

Lo que no existe en el equipo aparece desactivado o como «No detectado»; nada
se rellena con datos inventados. Solo se ejecutan los programas de la tabla de
`core/src/system.rs`, siempre sin shell.

## Comportamiento de la ventana

- Instancia única (`QLocalServer`): volver a ejecutar `dylanos-control-center`
  la cierra. El plasmoid hace exactamente eso al pulsar su icono y, si el binario
  no está instalado, vuelve a su desplegable QML.
- Se cierra con Esc (primero cierra la hoja abierta), al perder el foco o al
  lanzar una app. Tras perder el foco espera 450 ms el «alternar» del icono para
  que esa pulsación no la reabra.
- Wayland: con LayerShellQt se ancla como capa arriba a la derecha. X11: se
  coloca bajo la barra, a la derecha. Con KF6WindowSystem pide a KWin blur solo
  dentro del panel redondeado.
- El estado se consulta al abrir y cada 4 s mientras está abierta.

## Color de énfasis (igual que en DylanOS Configuration)

La paleta de la interfaz (botones activos, bordes, deslizadores, filas
seleccionadas y el filo especular de cada superficie de vidrio) sale de
`kdeglobals [General] AccentColor` — la misma clave y el mismo valor
`#RRGGBB` que guarda `System.accent` en **Personalización** de DylanOS
Configuration. Si la clave no existe o no es un color válido, se usa el
crimson de fábrica (`#DC143C`). El núcleo Rust (`system::accent()`) valida
el formato; `ui/src/theme.ts` (`applyAccent`) deriva el resto de tonos
(variantes de brillo y saturación con la misma relación HSL que tenía la
paleta crimson original) y los recalcula cada vez que llega un `appearance`
nuevo, así que cambiar el acento en Configuration se refleja la próxima vez
que se abre el panel (o en los 4 s siguientes si ya estaba abierto).

Los botones circulares (Wi-Fi, Bluetooth, KDE Connect, mosaico, proyectar,
modo oscuro, accesos…) usan una capa base casi transparente
(`Glass kind="button"`) en vez de la pastilla translúcida de las tarjetas
grandes, para que el blur del compositor se note detrás en lugar de leerse
como un disco sólido.

El filo especular crimson de marca (`AGENTS.md` → «línea especular superior
blanca translúcida + filo crimson») vive en el renderizador compartido de
Welcome (`apps/dylanos-welcome/shell/scenewidget.cpp`); ahí sigue siendo el
valor de fábrica para cualquier otra app que use ese renderizador (Welcome
no cambia). El Centro de Control pasa su propio color a través de la prop
`specularMid`, nueva en las primitivas (`View`/`Glass`), así que solo él
tiñe ese filo con el acento elegido.

## Compilar y probar

```bash
cd apps/dylanos-control-center-app/ui && npm ci && npm run build   # genera dist/control-center.js
cmake -S apps/dylanos-control-center-app -B /tmp/cc-build -GNinja && cmake --build /tmp/cc-build
QT_QPA_PLATFORM=offscreen /tmp/cc-build/dylanos-control-center \
  --bundle apps/dylanos-control-center-app/ui/dist/control-center.js \
  --backdrop branding/wallpapers/DylanOS-Dark.png --screenshot /tmp/cc.png
```

Opciones de QA: `--screenshot`, `--backdrop` (compone la captura sobre un fondo),
`--click x,y` (repetible), `--eval JS`, `--delay ms`, `--keep-open`.
Tiempos de arranque: `DYLANOS_CONTROL_CENTER_TIMING=1`. Diagnóstico del núcleo: `cargo run --bin dylanos-control-center-probe state`.

Tests: `python3 -m unittest scripts.tests.test_control_center` (con
`DYLANOS_CONTROL_CENTER_BIN=<binario>` añade la captura offscreen),
`cargo test --offline` en `core/` y `ctest` del build. `scripts/build.sh`
empaqueta el JS en el host y compila Rust y Qt en el chroot con
`liblayershellqtinterface-dev` y `libkf6windowsystem-dev` temporales.

## Validación en QEMU (2026-12-28)

Instalación real de la ISO 1.1.0-pre-beta (virtio-gpu, Plasma 6 en Wayland) con
el binario compilado en `work/chroot` (con LayerShellQt y KF6WindowSystem):

- El icono de la barra abre la emergente anclada arriba a la derecha, con blur.
- Datos reales de la VM: sin Wi-Fi ni Bluetooth («No detectado»), brillo no
  disponible, volumen y modo oscuro reales.
- No molestar «Durante 1 hora»: plasmashell lo aplica al instante (la campana de
  la barra pasa a tachada) y persiste tras reiniciar.
- Deslizador de volumen, Esc (hoja → ventana), clic fuera, segunda pulsación del
  icono (cierra sin reabrir) y lanzar la Calculadora (cierra el panel).
- Tiempos con `DYLANOS_CONTROL_CENTER_TIMING=1`: ventana visible a ~0,55 s del
  arranque del proceso; ~0,3 s son la inicialización de Qt/Wayland.

Repetido sobre la **ISO final** (`DylanOS-1.1.0-pre-beta-amd64.iso` regenerada
con `scripts/iso.sh`, sesión live en Wayland, autologin): el icono abre el
panel con los datos reales de la VM, la hoja de No molestar activa «Durante
1 hora» y la campana de la barra queda tachada al instante, Esc vuelve al
panel sin cerrar la ventana, una segunda pulsación del icono cierra sin
reabrir y una tercera reabre conservando el estado (No molestar seguía
activo), y el clic fuera cierra sin dejar ningún diálogo de fallo en pantalla.

## Pendiente

- Wi-Fi, Bluetooth, brillo y carátulas MPRIS con hardware real (la VM no los tiene).
- Arranque más rápido: mantener el proceso residente y oculto eliminaría los
  ~0,5 s de arranque a cambio de memoria residente.
- Notificaciones: siguen en el plasmoid de notificaciones de Plasma.
- Accesibilidad (AT-SPI) y traducciones, igual que en Welcome.
