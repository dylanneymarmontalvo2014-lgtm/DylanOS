# DylanOS Welcome

Bienvenida y configuración inicial de DylanOS. **Sustituye a KDE Plasma Welcome**
(`plasma-welcome` se purga del ISO y su lanzador/autostart se eliminan en `stage.py`).

Es una aplicación **nativa**: la interfaz está escrita en **React** (TypeScript), se
ejecuta en el motor JavaScript de Qt (`QJSEngine`) y un reconciliador propio la traduce
a un árbol de nodos que se maqueta (flexbox) y se pinta con `QPainter`, igual que haría
React Native. **No hay navegador, WebEngine ni WebKit.** Los datos reales los aporta un
núcleo **Rust** sin dependencias.

```
apps/dylanos-welcome/
├── core/      Núcleo Rust (staticlib, sin crates): apps, atajos, paquetes, sistema, estado
├── shell/     Contenedor Qt (C++): QJSEngine + SceneWidget (layout, pintado, eventos)
├── ui/        React + TypeScript: host/ (reconciler y primitivas), pages/, components/, data/, theme/, state/
├── assets/    Logo, fondos e iconos oficiales; icons/org.dylanos.welcome.* (icono propio)
├── tests/     fixtures/applications/*.desktop para QA sin instalar DylanOS
└── org.dylanos.welcome.desktop
```

## Recorrido

Bienvenida → Conoce DylanOS (escritorio, menú, Centro de control, archivos, configuración,
ventanas) → Aplicaciones → Atajos → Paquetes (IoT, Gaming, Development o ninguno) → Listo.
Tras «Explorar DylanOS» la ventana muestra una cuenta atrás: **si pasan 5 s sin pulsar
«Abrir de nuevo DylanOS Welcome» se cierra sola**.

## Qué es real

| Dato | Origen |
|---|---|
| Aplicaciones, nombre, icono, comando | Entradas `.desktop` instaladas (solo se listan las presentes) |
| Atajos globales | `~/.config/kglobalshortcutsrc` (y el skel). Marcados *Leído*, *Predeterminado* (el archivo no trae la acción) o *Código* (atajos internos de Explorer, de su QML) |
| Paquetes | `packages/{iot,gaming,development}/packages.list`; instalados con `dpkg-query`; tamaños de `apt-get -s` + `apt-cache show` (descarga, disco, nº de paquetes). Sin listas APT → «Sin catálogo APT» |
| Apariencia | `kdeglobals` (lectura) y `plasma-apply-colorscheme DylanOSDark/Light` (al cambiarla) |
| Crimson Glass | `kwinrc`; solo se informa (Configuration únicamente sabe *aplicarlo*) |
| Abrir app | `Exec` del `.desktop`, sin shell |
| Estado | `~/.local/state/dylanos/welcome-seen` y `welcome.state` |

La ilustración del recorrido usa los recursos del prototipo (fondos oficiales, logo e
iconos) dibujados con primitivas nativas; no son capturas.

**Límite de esta versión:** guarda el paquete elegido pero **no instala nada**; ofrece abrir
DylanOS Store.

## Compilar y probar

```bash
cd apps/dylanos-welcome/ui && npm ci && npm run build          # genera dist/welcome.js
cmake -S apps/dylanos-welcome -B /tmp/welcome-build -GNinja && cmake --build /tmp/welcome-build
QT_QPA_PLATFORM=offscreen DYLANOS_WELCOME_ASSETS=$PWD/apps/dylanos-welcome/assets \
  /tmp/welcome-build/dylanos-welcome --bundle apps/dylanos-welcome/ui/dist/welcome.js \
  --size 1180x780 --eval "__goto(1)" --screenshot /tmp/welcome.png
```

Opciones de QA: `--eval JS` (`__goto(n)`, `__tour(n)`), `--click x,y` (repetible),
`--delay ms`, `--screenshot ruta`, `--first-run`. Variables: `DYLANOS_APPLICATIONS_DIRS`,
`DYLANOS_PACKAGES_DIR`, `DYLANOS_KGLOBALSHORTCUTS`, `DYLANOS_WELCOME_ASSETS`.

Tests: `python3 -m unittest scripts.tests.test_welcome` (con `DYLANOS_WELCOME_BIN=<binario>`
añade la prueba de cierre automático), `cargo test --offline` en `core/`, `ctest` del build.
`scripts/build.sh` empaqueta el JS en el host (Node no entra en el ISO) y compila Rust y Qt
en el chroot.

## Arquitectura del renderizador

- `ui/src/host/reconciler.ts` — `react-reconciler` → llamadas `host.create/setProps/append…`.
- `ui/src/host/primitives.tsx` — `View`, `Text`, `Img`, `Glyph`, `Input` con layout flex
  (`dir`, `gap`, `pad`, `flex`, `grid`, `wrap`, `abs`…), estilos y eventos.
- `shell/scenewidget.cpp` — layout flex, pintado (degradados, sombras, borde, especular),
  animaciones (`anim`, `transition`), scroll, foco con Tab, teclado y ratón. Arrastre
  (`onDrag`/`onDragEnd`, deslizadores), iconos con relleno sólido (`fill`) y el tamaño
  preferido del árbol (`preferredSize()`) los usa el Centro de Control, que compila este
  mismo archivo desde `apps/dylanos-control-center-app/` (no lo copia). El filo especular
  crimson de cada superficie de vidrio admite `specularMid` (color opcional por nodo); sin
  esa prop sigue siendo el crimson de marca, como en Welcome.
- `core/src/lib.rs` — única puerta C (`dw_call`) que devuelve JSON; la capa Qt la llama en un
  hilo y entrega el resultado a React.

## Pendiente

- **Accesibilidad**: el árbol pintado no expone aún roles a AT-SPI (hay foco por teclado y
  anillo de foco, pero no lector de pantalla).
- **Desenfoque**: KWin solo desenfoca regiones declaradas; la ventana usa translucidez sin blur.
- **Instalar el paquete elegido** con PackageKit + polkit.
- Redimensionado por bordes (la ventana se mueve y maximiza; el tamaño es fijo salvo maximizar).
- Traducciones (los textos viven en `ui/src/data/`).
