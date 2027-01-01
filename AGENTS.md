# DylanOS — Mapa del Repositorio (memoria persistente)

DylanOS Crimson: distribución ligera basada en Debian 13 (trixie) + KDE Plasma 6 + Qt 6.8,
con identidad visual propia (crimson #DC143C sobre negro). Rama principal: **development**.
Remoto: SSH (`git@github.com:dylanneymarmontalvo2014-lgtm/DylanOS.git`). Documentación
técnica viva: `docs/architecture.md`. Este archivo es el índice operativo de reglas.

## Reglas de oro (no revertir accidentalmente)

- **DylanOS Explorer es el ÚNICO explorador de archivos** (`org.dylanos.explorer`): motor
  KIO real; el paquete `dolphin` no se envía (build.sh lo purga). Spotlight y workspace
  abren carpetas con `dylanos-explorer`, nunca con dolphin. El acceso "Archivos" del menú
  SIEMPRE ejecuta el binario real: stage.py borra `org.dylanos.files.desktop` (artefacto
  viejo que abría el workspace) y copia el `.desktop` canónico de la app; `dylanos --page
  explorer` NO existe (el workspace solo acepta welcome/files/notes/dev/monitor/settings).
  El `mimeapps.list` del skel asocia `inode/directory` al Explorer.
- **DylanOS Configuration es el ÚNICO centro de configuración** (`dylanos-configuration`,
  20 páginas (System, About, Personalization, Network, Bluetooth, Apps, Accounts,
  DateTime, Privacy, Power, Accessibility, Updates, Display, Sound, Notifications,
  Storage, CrimsonGlass, Gaming, IoT, LoginManager); `SystemService` con
  kcmshell6/nmcli/pactl/bluetoothctl/plasma-apply-*).
  Los demás centros (systemsettings, kinfocenter, otros DE) se ocultan con NoDisplay desde
  `scripts/stage.py`. El paquete `systemsettings` SE CONSERVA: aporta `kcmshell6`.
- **El instalador autenticará su cliente local**: el cliente nativo genera un secreto
  efímero y lo entrega al backend por un canal heredado; toda operación POST exige
  `Authorization: Bearer <token>`. No habilitar endpoints mutantes sin este canal ni
  reutilizar un backend ajeno que ya ocupe el puerto 8088.
- **Firefox ESR es el navegador predeterminado temporal**: se instala en la ISO y los
  defaults de sistema y skel usan `firefox-esr.desktop`. DylanOS Browser sigue en
  desarrollo; si hay un payload candidate, `scripts/build.sh` lo verifica y empaqueta.
- **Una sola app por función**: sin kcalc (la oficial es `calculator`), sin
  VSCodium (el editor es Visual Studio Code, paquete `code`, repo apt oficial de Microsoft),
  sin Konsole (la terminal oficial es `dylanos-console`, basada en Kitty) y sin
  `plasma-systemmonitor` (el monitor oficial es `dylanos-process`).
- **El Login Manager publica datos personales con acceso mínimo**: el catálogo
  instalado vive en `/usr/share/dylanos/login-manager/catalog/catalogo.json`.
- **Las fotos publicadas por Login Manager no son públicas**: usan directorio `0750`,
  archivo `0640` y grupo `sddm`, nunca lectura `0644`.
- **NUNCA mostrar "Discover/plasma-discover" al usuario**: la tienda es `dylanos-store`.
- **KWallet se mantiene** (plasma-nm guarda credenciales Wi-Fi con él).
- **Las apps DylanOS siguen el color de énfasis** (`kdeglobals [General] AccentColor`,
  que escribe Configuration → Personalización; crimson de fábrica). Hosts C++ incluyen
  `dylanosaccent.h` y llaman `DylanosAccent::install(&engine)` antes de cargar QML; hosts
  PySide6 usan `dylanos_accent.install(engine)`. Copias canónicas en `scripts/theme-tokens/`
  (`test_accent.py` exige que no diverjan). El singleton `ThemeTokens` lee `dylanosAccent`
  y deriva tonos con `tint("#color-crimson-del-diseño")`: con el acento de fábrica el
  resultado es idéntico. No escribir el acento como literal en temas de apps; el rojo de
  peligro (borrar, errores) NO se tiñe. `accentText` da texto legible sobre el acento.
  Nunca nombrar propiedades `on<Mayúscula>` (Qt las toma por manejadores y valen negro).
  Workspace y Spotlight usan un `qmldir` de directorio (`singleton Theme 1.0 Theme.qml`):
  `import Theme` NO resuelve. QA: `DYLANOS_ACCENT=#2f7be8` fuerza un acento.
  Welcome/Centro de Control (React) aplican el mismo `tint` desde su núcleo Rust.
- **Crimson Glass** se configura solo desde Personalización en DylanOS
  Configuration. Usa KWin/Plasma/Aurorae/GTK, genera el tema de usuario bajo
  `~/.local/share` y respalda por clave en
  `~/.local/state/dylanos/crimson-glass/backup.json`; no crear otro configurador,
  daemon ni inyectar código en apps de terceros. El perfil general usa blur 7,
  ruido 4 y animaciones adicionales desactivadas; conservar la degradación por
  software y no devolver los valores altos sin una medición. Regla de color: el
  acento marca estado (activo, foco, selección, acción principal); superficies
  y filos son neutros, y en el material el acento es solo la línea interior
  superior. `CrimsonGlassService::materialProfile()` es la única fuente de
  opacidades (SVG de usuario y vista previa vía `effectiveEffects`);
  `generate-theme.py` (`GLASS_*`) envía los mismos valores de fábrica. Tokens
  1.2 (foco, estados, elevación, semántica) en `docs/design/crimson-glass.md`.
- **Baloo no indexa por defecto en perfiles nuevos** (`configs/plasma/skel/baloofilerc`):
  Spotlight lee `.desktop`/proyectos y Explorer usa KIO. No quitar el paquete ni
  tocar preferencias existentes; el usuario puede reactivarlo desde KDE.
- stage.py SIEMPRE hace staging a un root explícito y es idempotente (borra artefactos
  obsoletos: discover, dolphin, kcalc, org.dylanos.settings.desktop,
  org.dylanos.files.desktop…).
- `previews/` y docs históricos (`docs/*-2026-*.md`, `docs/superpowers/`, `.superpowers/`)
  son registros: no reescribirlos. `.claude/worktrees/` es un worktree viejo: no editar.
- Comentarios y UI en español. Sin simulaciones: cada control ejecuta la acción real.

## Colores oficiales (branding/colors/dylanos.conf)

- DYLANOS_RED=#DC143C · BLACK=#0A0A0A · WHITE=#FFFFFF · GRAY=#1A1A1A · LIGHT_GRAY=#B3B3B3
- Gradientes UI: primary `#e81740→#ad0a2a`, hover `#ff2a54→#c90e33`, down `#9c0b28→#7a051d`.
- "Liquid glass": bordes `#ff5274`/`#2e2736`, línea especular superior blanca translúcida.

## Estilo Crimson (modernización 1.1)

El escritorio DylanOS ha sido modernizado con inspiración en macOS:
- **Vidrio líquido**: paneles, dock y decoración de ventanas con relleno translúcido, línea especular superior blanca translúcida + filo crimson, bordes finos en crimson (#DC143C) y blur de compositor (Crimson Glass).
- **Esquinas grandes**: radio 20-26 px en marcos de ventana y paneles (era 12-18 px).
- **Botones semáforo Crimson**: círculos de 22 px (era 18 px), colores suaves, trazos más gruesos al pulsar.
- **Paneles más translúcidos**: opacidad 0.88/0.72 (era 0.96/0.82), sombra más suave (0.22 vs 0.30).
- **Dock**: degradado oscuro translúcido, borde blanco translúcido, doble línea especular (blanco + crimson) en el borde superior.
- **Esquema de color**: negros más profundos (18,18,22 / 26,26,30), vínculo azul más vivo (130,180,255), hover de acento #FF2A54.
- **GTK**: ventanas 16 px de radio, headerbars 52 px con radio superior, botones 34 px y radio 10 px, entradas 10 px, popovers 16 px, pestañas 10 px, scrollbars más grandes.
- **Diseño Órbita**: islas superiores de 52 px (era 48 px), dock inferior de 124 px (era 118 px), gridUnit por defecto 20.
- **Wallpapers**: capas de colinas translúcidas con acento crimson tenue en la parte superior.
- **Plasmoids**: isla y orbita con bordes más definidos y fondos más translúcidos.

## Reglas de ventanas y QML (lecciones de la 1.0 beta)

- Qt parsea colores de 8 dígitos como **#AARRGGBB** (NO #RRGGBBAA de CSS). Confundir el
  orden dejó la Configuration en negro (fondo casi transparente sobre ventana frameless).
- En Items hijos, `state` sin calificar resuelve a la propiedad integrada `Item.state`:
  usar SIEMPRE `root.state` para objetos de datos.
- Cada QML que use el singleton `Theme` debe importar `org.dylanos.configuration`.
- `font.pixelSize` es int: `12.5` invalida el componente entero al cargarlo (la página
  «Pantalla de acceso» de Configuration salió en blanco por eso).
- Configuration: `System.audio()/network()/bluetooth()` solo leen la caché; cada página
  llama a `refresh*()` y escucha `*Changed`. Toda tarea de `runAsync`/`execAsync` emite
  `taskDone(tag, ok, salida)`. Botones de `Dlg` en `actions: [...]`. Reglas en su README.
- No redefinir propiedades FINAL de QQuickPopup (p. ej. `dim`); no usar `Overlay.*` con
  `import QtQuick.Controls.Basic`; declarar `required property int index` en delegates
  Repeater que usan `index`; hijos de Row/Column no pueden usar anchors horizontales/verticales.
- Ventanas DylanOS: `Qt.FramelessWindowHint` + controles integrados (semáforos izquierda,
  `startSystemMove()`). `setDesktopFileName` = nombre del `.desktop` sin extensión
  (app_id Wayland); `StartupWMClass` para X11. Apps de terceros: decoración Aurorae
  DylanOS (negra, sin banda gris; regenerar con `python3 scripts/lib/generate-theme.py aurorae`).
- **Crimson-glass = marco translúcido + blur del compositor.** KWin 6.3 solo desenfoca
  donde la decoración expone una región: los ids `mask-*` del SVG son esa región, así que
  NUNCA se les pone `fill-opacity` (los `decoration-*` translúcidos van fuera del grupo de
  la máscara). Theme `DylanOS-Crimson-Glass`, perfil en `configs/plasma/skel/kwinrc`
  (`Effect-blur`, `Effect-translucency` — minúsculas, son los nombres que leen blur.kcfg y
  ScriptedEffect) y selector en Configuration → Personalización → Apariencia. El motor
  conserva un respaldo recuperable y, al apagar, descarga los efectos mediante
  `org.kde.kwin.Effects /Effects unloadEffect(...)`:
  `reconfigure` solo carga efectos. No sustituir el theme por uno opaco.
- Barra superior tipo menú: `com.dylanos.activeapp` (nombre completo de la app activa,
  sin cortes) + appmenu; se oculta sola en **pantalla completa real** vía
  `hiding=letwindowscover` (KWin; maximizada NO la cubre). Dock inferior: icontasks flotante.

## Estructura

- `apps/workspace/` — App QML/Python (PySide6) con 6 páginas; ventana DylanOS frameless
  (título y semáforos integrados en su barra). En el ISO: `/usr/share/dylanos/workspace`,
  wrapper `/usr/bin/dylanos --page <key>`. Su action("settings"|…) lanza `dylanos-configuration`.
- `apps/dylanos-app-center/`, `apps/calculator/` — apps nativas; calculadora
  oficial (kcalc NO se envía). Calculator también es frameless con semáforos.
- `apps/dylanos-store/` — **DylanOS Store nativa**: fork de plasma-discover 6.3.6, UI 100%
  propia, datos reales vía libdiscover (PackageKit+AppStream+Flatpak). Binario `dylanos-store`,
  DBus `org.dylanos.dylanos-store`, desktop `org.dylanos.store.desktop`. QA de captura:
  `dylanos-store --screenshot out.png --size 1280x800 --view home` (chroot, con DBus).
- `apps/dylanos-spotlight/` — Búsqueda rápida (Python, ventana frameless).
- `apps/dylanos-welcome/` — **DylanOS Welcome**: bienvenida nativa que SUSTITUYE a KDE
  Plasma Welcome (`plasma-welcome` se purga en build.sh; stage.py borra su lanzador y
  autostart y escribe `/etc/xdg/autostart/org.dylanos.welcome.desktop` con `--first-run`).
  React (ui/, TypeScript) corre en `QJSEngine` con reconciler propio y se pinta con
  QPainter (shell/); NADA de navegador/WebEngine. Núcleo Rust sin dependencias (core/) con
  datos reales (.desktop, kglobalshortcutsrc, dpkg y apt-get -s). Tras «Explorar» se cierra
  sola a los 5 s salvo «Abrir de nuevo». Icono `org.dylanos.welcome`. No instala paquetes
  todavía. QA: `scripts/tests/test_welcome.py`; detalles en su README.
- `apps/dylanos-browser/` — **DylanOS Browser en desarrollo**: fork vendorizado de
  Zen/Gecko. `npm run build:linux -- candidate` genera un payload ignorado con inventario
  SHA-256; cuando está presente, `scripts/build.sh` lo verifica, construye el `.deb`
  dentro del chroot y lo instala. Desktop ID `org.dylanos.browser.desktop`.
- `apps/dylanos-process/` — monitor nativo de procesos/recursos, integrado en build y staging.
- `apps/com.dylanos.dashboard/` — plasmoid histórico; staging lo elimina y no se incluye en el layout actual.
- `apps/com.dylanos.dock/`, `apps/com.dylanos.activeapp/`, `apps/com.dylanos.search/`,
  `apps/dylanos-control-center/` — Plasmoids (dock alternativo, nombre de app activa,
  lupa que lanza Spotlight, centro de control con bandeja). El diseño Órbita ya no usa
  `com.dylanos.activeapp`: la búsqueda y el centro de control van en la píldora de arriba a la derecha.
- `apps/com.dylanos.isla/`, `apps/com.dylanos.orbita/` — Plasmoids del diseño Órbita: la
  isla negra del centro de arriba (hora y música por MPRIS) y el reloj en anillo carmesí
  con burbujas de CPU, memoria y disco a la derecha del escritorio. El fondo en píldora de
  los paneles sale de `scripts/gen-panel-background.py`.
- `apps/dylanos-widgets-clock/`, `apps/dylanos-widgets-calendar/`,
  `apps/dylanos-widgets-weather/`, `apps/dylanos-widgets-battery/`,
  `apps/dylanos-widgets-resources/`, `apps/dylanos-widgets-network/`,
  `apps/dylanos-widgets-notes/`, `apps/dylanos-widgets-media/`,
  `apps/dylanos-widgets-calculator/`, `apps/dylanos-widgets-shortcuts/`,
  `apps/dylanos-widgets-photos/`, `apps/dylanos-widgets-screenshot/`,
  `apps/dylanos-widgets-clipboard/`, `apps/dylanos-widgets-todo/`,
  `apps/dylanos-widgets-worldclock/`, `apps/dylanos-widgets-pomodoro/`,
  `apps/dylanos-widgets-disk/`, `apps/dylanos-widgets-updates/`,
  `apps/dylanos-widgets-info/`, `apps/dylanos-widgets-nextevent/`
  — **DylanOS Widgets**: los 20 plasmoides del escritorio
  (`com.dylanos.widgets.*`). Cada uno es autocontenido y lleva su copia de
  `apps/dylanos-widgets-lib/` (tokens, datos, calculadora, `WidgetCard`,
  `WidgetHeader`, `WidgetShell`, `WidgetMeter`); `test_widgets.py` exige que las
  copias no diverjan y que ningún widget declare colores fuera de los tokens. El
  layout por defecto NO se crea desde `layout.js`: `scripts/dylanos-widget-layout`
  añade los accesos del escritorio una vez por usuario instalado; en live no pone nada.
  `apps/dylanos-widgets-lib/` — librería común (JS `pragma library`, mismo patrón
  que `PomodoroClock.js`; un singleton QML exigiría import path real).
  `apps/dylanos-widgets/` — **Galería de Widgets** (`dylanos-widgets`), app QML
  frameless con el catálogo de 20 widgets y su contrato de datos.
  `scripts/new-widget.py` genera el andamiaje y `--sync` reinstala la librería en
  todos los paquetes.
  Límites declarados en el widget, nunca datos simulados: Clima sin proveedor -
  Portapapeles sin historial (xclip va en el perfil) y Próximo evento leyendo un
  `.ics` local (la imagen no trae calendario de sistema).
- `apps/dylanos-control-center-app/` — **Centro de Control nativo** (`dylanos-control-center`,
  `org.dylanos.controlcenter`): emergente del icono de la barra. React en `QJSEngine` pintado
  con el `SceneWidget` de Welcome (CMake compila `apps/dylanos-welcome/shell/`, NO se copia)
  + núcleo Rust sin dependencias con datos y acciones reales (nmcli, bluetoothctl, pactl,
  PowerDevil/brightnessctl, playerctl, plasmanotifyrc). Instancia única: relanzarlo la cierra;
  el plasmoid `com.dylanos.controlcenter` lo lanza y solo usa su desplegable QML si falta el
  binario. Ajustes siempre vía `dylanos-configuration --page …`. Su paleta sigue el color de
  énfasis de `kdeglobals [General] AccentColor` (el mismo que System.accent en
  Personalización; crimson de fábrica si no existe); los botones circulares usan una capa
  base casi transparente para que se note el blur detrás. `prototipos/` son maquetas
  HTML con datos simulados y no se instalan. QA: `test_control_center.py`; detalles en su README.
- `apps/dylanos-explorer/` — **DylanOS Explorer**: KIO real (KDirLister, KFilePlacesModel,
  FileUndoManager, OpenUrlJob) + operaciones reales en FileOperations (crear archivo y
  carpeta, renombrar, copiar/mover con progreso, papelera/restore/vaciar). Tests reales
  ctest (`tests/tst_fileoperations.cpp`). Icono de app_id: `org.dylanos.explorer`.
- `apps/dylanos-login-manager/` — **DylanOS Login Manager**: la pantalla de acceso.
  Host PySide6/QWebEngine que ocupa el lugar del greeter de SDDM con PAM real, helper
  privilegiado con polkit y catálogo; detalles y reglas en la sección propia más abajo.
- `apps/dylanos-session-reveal/` — **DylanOS Session Reveal**: bienvenida post-login y
  revelación escalonada del escritorio (`dylanos-reveal-daemon` + plugin QML
  `org.dylanos.reveal` + efecto KWin `themes/kwin/effects/dylanos-desktop-reveal/` +
  `Splash.qml` con `~/.face`, luces orbitales y fondo de escritorio difuminado). Actúa tras
  el login y al encenderse o desbloquearse la pantalla (tapa de laptop, DPMS, suspensión).
- `apps/dylanos-configuration/` — **DylanOS Configuration**: páginas base + Crimson Glass
  + **Pantalla de acceso** (LoginManagerService y LoginManagerPage).
  QA: `dylanos-configuration --page <p> --screenshot out.png --size 1280x800` (offscreen;
  stderr debe quedar limpio). `sysInfo()`: CPU con cadena de fuentes (/proc/cpuinfo
  "model name" o "Hardware" → `lscpu` "Model name:" → "Procesador de N núcleos") porque
  el kernel OMITE "model name" cuando la marca del CPUID está vacía (p. ej. QEMU TCG con
  `-cpu max`) y la página quedaba en "—"; RAM redondeada: MemTotal recorta la memoria que
  reserva el firmware, así que se ajusta a la potencia de dos más próxima si queda a
  ≤10 % (7,6 GiB → "8 GB", 15,4 → 16, 11,6 → 12; nunca "7.60 GB").
- IoT de usuario: `packages/iot/catalog.json` (20 apps) + cinco perfiles JSON;
  IoTService/QML en Configuration y resumen/atajo en Control Center. Diferenciarlo
  siempre de `scripts/build.sh --iot` (perfil de imagen). No inicia servicios ni
  ejecuta flasheos; detalles y límites actuales en `docs/iot.md`.
- `apps/archivos/` — prototipo histórico, NO se envía.
- `branding/` — logo.png (`distributor-logo-dylanos`), colors/, wallpapers/, icons/.
- `themes/` — look-and-feel `org.dylanos.crimson` (layout de 2 paneles), aurorae (negra),
  SDDM `DylanOS-Crimson`, GRUB, Plymouth, GTK DylanOS-Crimson(+Light, GTK3+GTK4), color-schemes.
- `configs/` — skel de Plasma (kwinrc aurorae, kdeglobals, GTK, mimeapps), configuración
  de Kitty/Neofetch y bashrc propio con prompt y recomendaciones fantasma.
- `Makefile` — incluye `make iso-validated` (build → ISO → test-iso en secuencia) y `BUILD_JOBS=N`.
- `scripts/` — `build.sh` (chroot aislado; transacción APT agrupada, hasta 4 jobs CMake
  configurables con `DYLANOS_BUILD_JOBS`, purga -dev, dolphin, kcalc y konsole al final),
  `iso.sh`, `stage.py`, `check.sh`, `test_QEMU.sh`, `lib/generate-theme.py` (aurorae etc.),
  `lib/packages.sh`. `scripts/tests/` — unittest Python + test_packages.sh.
- `installer/dylanos-installer/` — Instalador nativo Qt WebEngine.
- `artifacts/sddm-qa/` — capturas y métricas de la validación del SDDM (Test Greeter).
- `packages/{build,default,development,gaming,iot}` — listas de paquetes del ISO.

## SDDM (tema DylanOS-Crimson)

- Referencia visual oficial: `previews/pantalla de bloqueo/sddm_preview.png` (idéntica a
  `previews/DylanOS shell/sddm_preview.png`). Autenticación 100% real vía `sddm.login()`,
  usuarios reales del sistema (userModel) y foto de perfil de AccountsService donde estaba
  el icono de huella; el texto de la huella ES el campo de contraseña real. Apagar/Reiniciar/
  Suspender con `sddm.powerOff()/reboot()/suspend()`. El clima/música de las tarjetas es
  contenido de referencia (un greeter no accede a esos datos); reloj/calendario reales.
- Capturas de QA **opt-in**: `theme.conf → screenshot=<ruta>` ejecuta un grab del render
  tras 1,2 s (vacío en producción). Validación: `QT_QPA_PLATFORM=offscreen sddm-greeter
  --test-mode --theme <copia con background local>`; los errores deben mostrar
  ReferenceError/TypeError/fallback ausentes. Métricas en `artifacts/sddm-qa/`.

## DylanOS Login Manager (prototipo HTML convertido en login real)

- **Es el greeter real**: el prototipo adjunto (`index.html` + `js/dylanos-login.js`) es
  el tema SDDM; el host `apps/dylanos-login-manager/host/dylanos-login-greeter.py`
  (PySide6 + QWebEngineView) ocupa el lugar de `sddm-greeter-qt6` y habla su protocolo
  (PAM real). El binario original queda como `sddm-greeter-qt6.sddm-original`; con otros
  temas el lanzador delega en él. NO reescribir el prototipo a QML ni rediseñarlo.
- **Fidelidad diff 0**: con los datos del prototipo el render es idéntico píxel a píxel
  (artifacts/login-manager-qa/prototipo.png). La personalización vive en una capa CSS
  inerte salvo con `data-dylanos="personalizado"`; el acento pasa por
  `--dylanos-primario(-rgb)` con el MISMO valor por defecto (#DC143C / 220,20,60).
- **Regla de datos**: nunca se inventa un valor. Las 7 tarjetas del prototipo se ven
  siempre; sin dato muestran un estado vacío con su motivo («Sin eventos próximos»,
  «--°» + «Consultando el clima…»…). Clima: ubicación de Configuration o ciudad de la
  zona horaria (zone1970.tab), consultado en segundo plano (`ClimaEnSegundoPlano`).
  Evento → .ics, música → MPRIS, batería → /sys/class/power_supply, disco → statvfs.
  El `.ics` se copia a /var/lib/dylanos/login-manager/agenda.ics. Fotos en
  /var/lib/dylanos/login-manager/fotos. El greeter corre como `sddm` y no puede leer /home.
- **Configuración del login**: `loadSettings` solo fusiona objetos con objetos (antes
  listas y textos se volvían `{}` al releer y se perdían recordatorios/usuario).
- **Atajos: máximo 4** (`MAXIMO_ATAJOS` en el tema, `maximumShortcuts()` en el servicio).
  Catálogo: `apps/dylanos-login-manager/catalog/catalogo.json` (12 atajos, 18 widgets).
- **Variantes**: completa (7 widgets del prototipo), sencilla (3), mínima (solo reloj y
  acceso, `posicion_paneles="solo-centro"`). El espejo es CSS `row-reverse` — mover nodos
  por JS lo DUPLICA y descuadra la composición.
- **Configuración**: `/etc/dylanos/login-manager.json`, plantilla en
  `web/config/variables.json`, cada elemento separado por nombre. Página
  «Pantalla de acceso» en Configuration (`LoginManagerService`, ruta `login-manager`),
  con vista previa = captura del greeter real (`--preview --screenshot`).
- **QWebChannel es asíncrono**: los slots con retorno devuelven undefined sin callback;
  el estado inicial viaja como JSON literal en el puente. `quint32` del protocolo SDDM =
  4 bytes big-endian (escribirlos a mano); la longitud de QString son bytes UTF-16.
- **QA**: `python3 -m unittest scripts.tests.test_login_manager` (fidelidad diff 0
  con Playwright o el Chromium del sistema, variantes PNG, lienzo sin bandas, cambio de
  cuenta, helper, staging, protocolo) y `tst_loginmanager` (servicio de Configuration).
  Detalles y límites en `docs/login-manager.md`. Escala del lienzo: `transform: scale()`
  sobre 1440×960 — `zoom` reflowa y movería las columnas; en otra proporción el lienzo se
  ensancha/alarga en px CSS (sin bandas). `max-width:100%` del prototipo hay que anularlo.
- **Prototipo versionado** en `apps/dylanos-login-manager/prototipo/` (no se instala);
  `web/index.html` SOLO se regenera con `scripts/lib/generar-tema-login.py` (`--check`
  en los tests). `fonts-liberation` es obligatorio: sin él los atajos salen con serifa.
- **QWebChannel devuelve Promises**: nunca comparar una llamada con `=== true`. Cuenta:
  `usuario_predeterminado` → `[Last] User=` de `/var/lib/sddm/state.conf` → primera; foto
  más reciente legible (AccountsService en la práctica, homes 0700).

## DylanOS Console

- **Única terminal**: Kitty, lanzada siempre mediante `/usr/bin/dylanos-console`; nombre
  visible `DylanOS Console`, desktop/app id `org.dylanos.console`, icono propio
  `branding/icons/dylanos-console.{svg,png}`. Los lanzadores genéricos de Kitty se ocultan
  y `build.sh` purga `konsole` de chroots reutilizados.
- Configuración: `configs/kitty/kitty.conf` (JetBrains Mono, paleta Crimson,
  opacidad 0,40, blur 24, pestañas minimalistas, 50.000 líneas); se instala tanto en
  `/etc/xdg/kitty` como en el skel.
- Neofetch sustituye a Fastfetch. Debian 13 ya no publica el paquete original: se instala
  `neowofetch` (fork compatible mantenido) y `/usr/bin/neofetch` es el wrapper estable de
  DylanOS. `configs/neofetch/config.conf` usa el backend gráfico `kitty` y la imagen real
  `branding/logo.png`, instalada como `/usr/share/dylanos/neofetch/logo.png`; no hay ASCII.
- `configs/neofetch/config.conf` sustituye tres funciones de neowofetch y no se
  debe volver al comportamiento original: `get_window_size` lee los píxeles con
  `TIOCGWINSZ` (la consulta `\e[14t` leía stdin y mezclaba lo tecleado),
  `display_image` escribe el protocolo gráfico de Kitty con `q=2` (`kitty +kitten
  icat` activaba el protocolo de teclado: «6;;116u…» en el prompt) y
  `make_thumbnail` escala el logo de 108 px con Lanczos (`-scale` lo pixelaba).
  `dylanos.bashrc` apaga el eco mientras se dibuja. Los bloques de color van como
  `█` en octal (neowofetch fuerza `LC_ALL=C`). QA: `test_console_neofetch.py`.
- `configs/bash/dylanos-ghost.sh` completa desde historial o comandos y lo acepta con
  Tab o flecha derecha. No repinta la línea al teclear: los bindings por carácter
  encadenaban macros de Readline ("maximum macro execution nesting level exceeded") y
  bloqueaban la entrada. Solo registra binds en Bash interactivo; debe poder sourcearse
  sin ruido en modo no interactivo.
- QA principal: `test_shell_contract.py` ejecuta una recomendación real y su aceptación;
  `test_staging.py` valida launcher, app id, iconos, Neofetch, limpieza heredada y defaults;
  `test_packages.sh` valida Kitty/Neowofetch/ImageMagick, el wrapper y la ausencia de
  Konsole/Fastfetch.

## QA (ejecutar antes de entregar)

```bash
DYLANOS_PYTHON=/tmp/opencode/venv/bin/python bash scripts/check.sh
```

- Valida: bash -n de todos los .sh, shellcheck, test_packages.sh, unittest completo módulo a
  módulo (proceso propio por suite; incluye test_store.py), compileall, staging (con
  desktop-file-validate) y carga QML offscreen de las 6 páginas del workspace + variante light.
- PySide6/psutil NO están en el python3 del sistema: usar venv (`/tmp/opencode/venv`) o
  instalar `python3-pyside6` + `python3-psutil` (los que usa el ISO: PySide6 6.8.2.1).
- Tests clave: `test_staging.py` (11 desktop entries org.dylanos.*, sin dolphin/kcalc/settings),
  `test_configuration.py` (app + staging), `test_sddm_theme.py` (Test Greeter real),
  `test_desktop.py` (layout de paneles con node), `test_store.py`, `test_ui.py`,
  `test_workspace.py`, `test_backend.py`, `test_browser_contract.py`,
  `test_browser_package.py`, `test_packages.sh`, `test_login_manager.py` (login:
  fidelidad diff 0 del prototipo, variantes, helper, staging y límite de 4 atajos;
  las capturas PNG requieren Chromium/Playwright y se omiten con aviso si falta);
  el fork ejecuta además `python3 -m unittest discover -v scripts/dylanos 'test_*.py'`.
- QA nativas específicas: capturas offscreen de las 16 páginas base y Crimson Glass (stderr
  limpio), `ctest` del Explorer en el chroot (incluye createFile), Test Greeter del SDDM con
  captura opt-in (artefactos en `artifacts/sddm-qa/`), `bash scripts/test_QEMU.sh` para el ISO.
- El host de desarrollo puede tener Qt más viejo que el chroot (6.4 vs 6.8): los builds y QA
  finales de binarios SIEMPRE en el chroot (`work/chroot`); para rebuilds manuales, reinstalar
  antes los build-deps (`packages/build/packages.list`) porque build.sh los purga al final.

## Empaquetado

- DylanOS Browser: si se genera un candidato real con
  `cd apps/dylanos-browser && npm run build:linux -- candidate`, el build ISO valida
  `artifacts/phase-2/package/payload-manifest.json`, copia el payload al chroot,
  ejecuta `dpkg-buildpackage` y lo instala por APT. Puede usarse otro payload mediante
  `DYLANOS_BROWSER_ARTIFACT=/ruta/package`; si se solicita explícitamente y falta, o
  si cambia un hash, el build falla antes del frontend del instalador. Firefox ESR
  permanece instalado y predeterminado. `source.lock.json` conserva `unpublished` hasta
  que exista una URL fuente pública autorizada; no inventarla para builds locales.
- Visual Studio Code: paquete `code` del repo oficial `packages.microsoft.com/repos/vscode`
  (`packages/development/setup-repos.sh`, idempotente, borra restos de VSCodium). El
  `.desktop` que instala ese paquete es `com.microsoft.VSCode.desktop` (Icon=vscode) y es
  el ÚNICO id válido para fijar en el dock; NO existe `code.desktop` (el nombre del
  paquete NO es el nombre del .desktop) y fijarlo deja el icono del dock roto.
  Licencia del binario: la de Microsoft; documentada en `docs/licenses/assets.md`.
- build.sh purga al final: `-dev` exclusivos, `dolphin`, `dolphin-plugins`, `kcalc`,
  `konsole`, `codium` (chroots reutilizados). KF5/KWallet quedan según
  dependencias reales. Antes de purgar, `scripts/lib/runtime-libs.sh keep` marca
  manuales las bibliotecas que enlazan los binarios compilados con CMake (dpkg no
  las registra: sin esto el autoremove borró `libqcoro6core0t64`/`libflatpak0` y la
  Store no arrancaba en la ISO 1.1.0-pre-beta); tras el autoremove, `verify` hace
  fallar el build si a un binario propio le falta una biblioteca.
- Ejecutar `./scripts/build.sh` sin `sudo`: compila el frontend como el usuario actual y
  eleva privilegios internamente para el chroot. Si `work/chroot` existe, usar `--resume`.
  La entrada externa como root se rechaza para no dejar `node_modules`/`dist` con dueño root.
- ISO: `bash scripts/iso.sh` tras build.sh; manifest en `work/packages.manifest`.
  `iso.sh` re-ejecuta `scripts/stage.py` sobre el chroot ANTES del squashfs: los rebuilds
  manuales dejan el staging desactualizado y el ISO heredaría entradas `.desktop` y pines
  del dock viejos (así se coló un pin roto de VS Code en el ISO del 2026-10-21).

## Convenciones

- Comentarios y UI en español; código sin comentarios salvo los existentes.
- stage.py: staging SIEMPRE a un root explícito, idempotente (borra artefactos obsoletos).
- `previews/` y docs históricos (`docs/superpowers/`, `docs/*-2026-*.md`, `.superpowers/`) son
  registros: no reescribirlos. `unittest discover` (la flag de CLI) en docs históricos NO
  es una referencia a KDE Discover; no tocar.
- `.claude/worktrees/` es un worktree viejo (copia histórica): no editar.
- **Todo registro de issues debe realizarse en el GitHub Project "DylanOS issues":** el archivo `issues_record.md` es obsoleto y debe eliminarse después de migrar el control al proyecto. Los nuevos issues y el seguimiento deben hacerse exclusivamente en el GitHub Project.
- Git: mensajes estilo `feat(scope): …`/`fix(scope): …` en español, push por SSH a
  `origin development`. Nunca `git reset --hard` ni `git clean -fd` para "limpiar".
