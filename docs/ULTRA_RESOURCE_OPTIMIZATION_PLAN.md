# Plan de Optimización Ultra Resource — DylanOS

## Objetivo

Alcanzar los límites del sistema base en idle:
- **RAM:** ≤ 300 MB
- **CPU:** ≤ 3%
- **GPU:** ≤ 3%
- **Swap:** 0 MB
- **Interfaz:** 60 FPS estables

Y límites por aplicación oficial:
- **RAM:** ≤ 200 MB
- **CPU:** ≤ 3%
- **GPU:** ≤ 1%

---

## Análisis Actual — Áreas de Mejora Identificadas

### 1. SystemService (dylanos-configuration) — **ALTO IMPACTO**
- ✅ Ya usa async con `runAsync()` y cacheos
- ❌ Múltiples `QTimer::singleShot(0)` al inicio disparan 3 refresh simultáneos
- ❌ `iconThemes()` escanea directorios completos en hilo principal (bloqueante)
- ❌ `installedApps()` y `defaultAppCandidates()` parsean todos los .desktop síncronamente
- ❌ `sysInfo()` lee `/proc/cpuinfo` y `/proc/meminfo` síncronamente cada llamada
- ❌ Doble implementación de `runAsync()` (líneas 98-128 duplicadas)

### 2. Control Center (SystemStatus.qml) — **ALTO IMPACTO**
- ❌ **3 timers de polling activos** cuando el panel está expandido:
  - `fastPoll`: 5000ms (audio/brillo)
  - `slowPoll`: 15000ms (apariencia/media)
  - `wifiPoll`: 15000ms (Wi-Fi)
- ❌ Usa `P5Support.DataSource` con motor "executable" que lanza procesos externos
- ❌ `playerctl`, `nmcli`, `pactl`, `qdbus6` se ejecutan repetidamente
- ❌ No usa señales del sistema (DBus, NetworkManager, BluezQt) para eventos

### 3. Calculadora — **MEDIO IMPACTO**
- ✅ Simple, sin dependencias pesadas
- ❌ `Repeater` para 10 shortcuts de dígitos (overhead innecesario)
- ❌ `SystemPalette` y binding de colores en cada frame
- ❌ Gradiente complejo en Rectangle raíz

### 4. DylanOS Explorer — **MEDIO IMPACTO**
- ✅ Usa KIO (KDirLister) correctamente
- ❌ Múltiples `ResizeEdge` items (8) siempre presentes
- ❌ `ContextMenu` y diálogos instanciados siempre
- ❌ `Shortcut` × 22 siempre activos

### 5. DylanOS Store (fork Discover) — **ALTO IMPACTO**
- ❌ Código base grande (libdiscover + UI propia)
- ❌ Carga AppStream/PackageKit/Flatpak al inicio
- ❌ Requiere optimización profunda del backend

### 6. Session Reveal — **BAJO IMPACTO**
- ✅ Daemon ligero, solo `WakeMonitor`
- ❌ `QGuiApplication` con `setQuitOnLastWindowClosed(false)` mantiene event loop

### 7. Widgets (20 widgets + galería) — **ALTO IMPACTO**
- ❌ Cada widget tiene **copia completa** de `dylanos-widgets-lib/`
- ❌ `WidgetTokens.js`, `WidgetCard.qml`, `WidgetHeader.qml`, `WidgetShell.qml`, `WidgetMeter.qml` duplicados × 20
- ❌ `pragma library` en JS no comparte memoria entre instancias
- ❌ `CatalogCard` y `WidgetCatalog.js` en galería

### 8. Build System — **ALTO IMPACTO (tamaño ISO/RAM base)**
- ❌ Perfil `development` instala muchos paquetes -dev y de desarrollo
- ❌ `kde-plasma-desktop` trae dolphin, konsole, kcalc, firefox-esr (luego purgados)
- ❌ Rust toolchain instalado solo para compilar dylanos-process
- ❌ No hay flags de optimización agresivos (-O3, LTO, strip)