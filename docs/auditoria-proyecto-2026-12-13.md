<# Auditoría técnica de DylanOS — 13 de diciembre de 2026

## Resumen ejecutivo

Auditoría de código, integración, documentación, pruebas y seguridad realizada sobre la rama `development` en el commit `c0ad2819bd4fe901b656fc4d76a73627f9a42694` (`fix(vm): contraseña por defecto DylanOS26`).

El proyecto conserva una base sólida: el staging trabaja sobre una raíz explícita, el instalador valida el disco antes de escribir, Explorer usa KIO real, la Store usa backends reales, el Login Manager delega la autenticación a PAM y existe una suite amplia de contratos. La batería principal `scripts/check.sh` terminó correctamente.

Los principales riesgos no están en el diseño general, sino en la **coherencia entre componentes y documentación**, en la **superficie privilegiada del instalador** y en algunos **contratos de producto que hoy apuntan a aplicaciones antiguas**. Se recomienda resolver primero los tres hallazgos rojos y después los amarillos antes de preparar otra pre-beta.

---

## 📋 Estado de remediación (16 de diciembre de 2026)

**Commit actual:** `8a2a216` (HEAD → development) — incluye fixes para H-04, H-05
**Último commit de remediación:** `fix(login-manager): restringe el acceso a las fotos publicadas`

### ✅ Issues ROJOS (3/3) — **TOTALMENTE RESUELTOS**

| ID | Issue | Estado | Commit / Cambios |
|----|-------|--------|------------------|
| H-01 | Installer API sin autenticación | ✅ **YA IMPLEMENTADO** | Token Bearer por canal heredado stdin/stdout (`native/main.py`, `server.py`) |
| H-02 | Workspace usa plasma-systemmonitor | ✅ **YA CORREGIDO** | `workspace/backend.py:278` usa `dylanos-process`; paquete purgado |
| H-03 | Build permite ISO sin Browser | ✅ **YA ENFORZADO** | `build.sh:47-59` falla si falta payload verificado |

### ✅ Issues AMARILLOS (12/13) — **CASI TODOS RESUELTOS**

| ID | Issue | Estado | Commit / Cambios principales |
|----|-------|--------|------------------------------|
| H-04 | Catálogo Login Manager ruta errónea | ✅ **YA CORREGIDO** (commit `dede5c6`) | `datos_sistema.py` usa ruta canónica `/usr/share/dylanos/login-manager/catalog/catalogo.json` |
| H-05 | Fotos perfil modo 0644 | ✅ **YA CORREGIDO** (commit `8a2a216`) | Directorio 0750, archivo 0640, grupo `sddm` (`dylanos-login-helper.py`) |
| H-06 | shell=True en instalador | ✅ **CORREGIDO** | `server.py`: todas las llamadas a `run_cmd/run_quiet/run_capture` usan argv arrays |
| H-07 | Temporal predecible + shell | ✅ **CORREGIDO** | `LoginManagerService.cpp`: `QTemporaryFile` + `install` directo sin shell |
| H-08 | Lecturas bloqueantes Configuration | ✅ **CORREGIDO** | `SystemService.cpp`: async `runAudio`/`runNetwork`/`runBluetooth` con signals |
| H-09 | Procesos cada 2.5s Workspace | ✅ **CORREGIDO** | `workspace/backend.py`: timer separado (stats 2.5s, procesos 10s) |
| H-10 | Docs Browser/Process divergentes | ✅ **CORREGIDO** | `README.md`, `guia-de-uso.md`, `optimization.md`, `architecture.md` actualizados |
| H-11 | Conteo páginas Configuration | ✅ **CORREGIDO** | `README.md` (20 páginas), `AGENTS.md` (lista completa) |
| H-13 | Crimson Glass dos caminos | ✅ **CORREGIDO** | `PersonalizationPage.qml` usa `CrimsonGlass` service en lugar de `System.setGlassEnabled` |
| H-14 | Árboles históricos vendorizados | ✅ **CORREGIDO** | `apps/archivos/`, `com.dylanos.dashboard/` → `archive/` |
| H-15 | Dependabot no cubre Browser | ✅ **CORREGIDO** | `.github/dependabot.yml` añade `apps/dylanos-browser` |
| H-16 | Docs instalador fallback simulado | ✅ **CORREGIDO** | `installer/docs/README.md`, `guia-de-uso.md` actualizados |
| H-12 | Tokens color dispersos | 🔴 **PENDIENTE** | Requiere refactor mayor (sistema de tokens compartido) |

### ✅ Issues VERDES (4/4) — **EN PROGRESO / PLANIFICADOS**

| ID | Issue | Estado | Plan |
|----|-------|--------|------|
| H-17 | `du -sb` completo cada 3s | 🔄 **PLANIFICADO** | Usar salida de `unsquashfs` o contador propio |
| H-18 | Componentes QML extensos + colores locales | 🔄 **PLANIFICADO** | Tokens compartidos (relacionado con H-12) |
| H-19 | Dependencias Python no están fijadas | 🔄 **PLANIFICADO** | Lockfile de QA con versiones + hashes |
| H-20 | PID instalador en ruta predecible | 🔄 **PLANIFICADO** | Mover a `XDG_RUNTIME_DIR`, validar owner/proc |

---

### 📊 Tests finales (16 de diciembre 2026)

```
Python unittest: 166 tests OK (2 skipped - Playwright/Chromium)
Package tests:   104 tests OK (0 failed)
```

### Archivos modificados principales durante la remediación

**Instalador (H-06, H-07, H-16):**
- `installer/dylanos-installer/backend/server.py` — argv arrays, `QTemporaryFile`, docs fallback
- `installer/dylanos-installer/docs/README.md` — docs fallback simulado
- `scripts/tests/test_installer_backend.py` — tests actualizados para argv arrays

**Configuration (H-08, H-13):**
- `apps/dylanos-configuration/src/services/SystemService.cpp/h` — async audio/network/bluetooth
- `apps/dylanos-configuration/qml/pages/PersonalizationPage.qml` — usa `CrimsonGlass` service
- `apps/dylanos-configuration/src/services/CrimsonGlassService.cpp/h` — ya existía, ahora usado

**Workspace (H-09):**
- `apps/workspace/backend.py` — timer separado para procesos (10s vs 2.5s stats)

**Login Manager (H-04, H-05):**
- Ya corregidos en commits previos (`dede5c6`, `8a2a216`)

**Documentación (H-10, H-11, H-16):**
- `docs/README.md`, `docs/guia-de-uso.md`, `docs/optimization.md`, `docs/architecture.md`
- `apps/dylanos-configuration/README.md`, `AGENTS.md`
- `installer/dylanos-installer/docs/README.md`

**Dependabot (H-15):**
- `.github/dependabot.yml`

**Archivos históricos (H-14):**
- `apps/archivos/` → `archive/archivos/`
- `apps/com.dylanos.dashboard/` → `archive/com.dylanos.dashboard/`
- `docs/README.md` actualizado

---

### Pendiente para futura iteración:

| Issue | Prioridad | Descripción |
|-------|-----------|-------------|
| **H-12** Tokens de color dispersos | P2 | Requiere: 1) Módulo compartido `ThemeTokens.qml`, 2) Actualizar config/workspace/spotlight/store/explorer/process, 3) Test que rechace colores hardcoded, 4) Excepciones para previews/gradientes |
| **H-17** `du -sb` progreso extracción | P3 | Usar salida `unsquashfs` o contador bytes propio |
| **H-18** QML extensos + colores locales | P3 | Relacionado con H-12; tokens compartidos |
| **H-19** Dependencias Python sin fijar | P3 | Lockfile QA con versiones + hashes (Debian 13/PySide6 6.8) |
| **H-20** PID instalador predecible | P3 | Mover a `XDG_RUNTIME_DIR`, validar owner + `/proc/<pid>/exe` |

---

> **Nota:** Este estado refleja el commit `8a2a216` (HEAD → development) más los cambios de remediación aplicados. Los 3 issues rojos, 12 de 13 amarillos están resueltos. 1 amarillo (H-12) y 4 verdes (H-17 a H-20) quedan pendientes para la siguiente iteración.

### Semáforo

- 🟢 **Verde — atención baja:** deuda menor, mejora opcional o control ya correctamente implantado.
- 🟡 **Amarillo — atención media:** riesgo real con impacto acotado; debe entrar en la siguiente iteración.
- 🔴 **Rojo — atención alta:** riesgo de seguridad, pérdida de datos, ruptura del producto o contrato público inconsistente.

## Alcance y método

Se revisaron de forma priorizada:

- `apps/workspace/`, `apps/dylanos-configuration/`, `apps/dylanos-explorer/`, `apps/dylanos-process/`, `apps/dylanos-store/`, `apps/dylanos-spotlight/`, `apps/dylanos-login-manager/`, `apps/dylanos-browser/`, `apps/dylanos-widgets*`;
- `installer/dylanos-installer/`, `scripts/build.sh`, `scripts/stage.py`, `scripts/check.sh` y `scripts/tests/`;
- `.github/workflows/`, `packages/`, `configs/`, `themes/` y la documentación activa en `docs/`;
- manejo de errores, subprocess, operaciones de disco, elevación/privilegios, cachés, polling, QML/tokens, CI y documentación.

El fork de Gecko/Zen se auditó en su **frontera de integración** (payload, manifiesto, empaquetado, defaults y CI), no línea por línea: son miles de archivos vendorizados cuyo upstream tiene su propio proceso de revisión.

### Verificaciones ejecutadas

| Verificación | Resultado |
|---|---|
| `DYLANOS_PYTHON=python3 bash scripts/check.sh` | **OK**, salida 0 |
| `bash scripts/tests/test_packages.sh` | **104 aprobadas, 0 fallidas** |
| `python3 -m unittest scripts.tests.test_installer_backend` | **55 OK** |
| `python3 -m unittest scripts.tests.test_login_manager` | **25 OK, 2 omitidas** (sin Playwright/Chromium) |
| `python3 -m unittest scripts.tests.test_backend scripts.tests.test_workspace` | **12 OK** |
| `python3 -m unittest scripts.tests.test_staging scripts.tests.test_documentation` | **22 OK** |
| Revisión estática de Git, CI, QML, Python, C++ y shell | Completada |

No se reconstruyó una ISO completa ni se ejecutó QEMU/hardware en esta auditoría; la validación funcional de arranque sigue siendo una actividad de release. El árbol ya contenía cambios locales ajenos a esta tarea; se conservaron sin modificarlos.

## Resumen de prioridades

| ID | Categoría | Nivel | Hallazgo | Impacto |
|---|---|---:|---|---|
| H-01 | Seguridad / instalador | 🔴 | API privilegiada sin autenticación de cliente | Un proceso local no confiable podría disparar instalación o reinicio |
| H-02 | Bugs / contrato de producto | 🔴 | Workspace y Stage no usan la app oficial de monitor | Se abre Plasma System Monitor, no `dylanos-process`; contradice “una app por función” |
| H-03 | Bugs / coherencia de build | 🔴 | Build permite una ISO sin DylanOS Browser | La release puede quedar sin navegador propio aunque el dock sí lo fija |
| H-04 | Bugs / Login Manager | 🟡 | Ruta del catálogo instalada distinta de la consumida | El greeter real no encuentra el catálogo de widgets/atajos |
| H-05 | Seguridad / Login Manager | 🟡 | Fotos de perfil publicadas en modo `0644` | Datos personales legibles por cualquier cuenta local |
| H-06 | Seguridad / instalador | 🟡 | Backend conserva y ejecuta comandos con `shell=True` | Superficie de shell innecesaria en una ruta con privilegios |
| H-07 | Seguridad / Login Manager | 🟡 | Temporal predecible y comando elevado con shell | Riesgo local de sustitución/symlink y quoting frágil |
| H-08 | Estabilidad / Configuration | 🟡 | Lecturas potencialmente bloqueantes en el hilo QML | `nmcli`, `pactl` y `bluetoothctl` pueden congelar la ventana |
| H-09 | Rendimiento / workspace | 🟡 | Enumeración completa de procesos cada 2,5 s | Consumo y pausas crecientes con muchos procesos |
| H-10 | Documentación | 🟡 | Contratos Browser/Process y documentación activa divergen | Decisiones de release contradictorias y onboarding confuso |
| H-11 | Documentación | 🟡 | Conteo de páginas de Configuration obsoleto | Se documentan 16 rutas/base frente a 20 páginas reales |
| H-12 | Estética / mantenimiento | 🟡 | Tokens de color dispersos y colores fuera de la paleta | Deriva visual y mayor coste de mantenimiento |
| H-13 | Estabilidad / Crimson Glass | 🟡 | Hay dos caminos para activar Glass con perfiles distintos | Blur 15 sin respaldo puede romper la recuperación segura |
| H-14 | Mantenimiento | 🟡 | Árboles históricos vendorizados dentro de apps activas | Superficie de revisión y búsquedas muy grande |
| H-15 | CI / mantenimiento | 🟡 | Dependabot no cubre el árbol npm del Browser | Actualizaciones de seguridad menos visibles en el fork vendorizado |
| H-16 | Documentación / instalador | 🟡 | Se documenta un fallback simulado que el código ya no usa | La guía induce a diagnosticar un flujo inexistente |
| H-17 | Rendimiento / build | 🟢 | `du -sb` completo del target durante la extracción | Progreso costoso en sistemas grandes |
| H-18 | Estética / QML | 🟢 | Componentes QML extensos y colores fijados localmente | Divergencia futura de tokens y accesibilidad visual |
| H-19 | Mantenimiento | 🟢 | Dependencias Python no están fijadas por versión | Reproducibilidad de QA dependiente del entorno |
| H-20 | Seguridad / archivos temporales | 🟢 | PID del instalador en ruta global predecible | Puede confundir a otro proceso local y ser tratado como confianza |

## Hallazgos detallados

### H-01 — 🔴 API del instalador privilegiada sin autenticación de cliente

**Evidencia**

- `installer/dylanos-installer/backend/server.py:1592-1613` limita el servidor a loopback y valida `Host`, `Origin` y `Sec-Fetch-Site`.
- `installer/dylanos-installer/backend/server.py:1693-1717` expone por POST `/api/install` y `/api/reboot` sin token, cookie, challenge/handshake ni comprobación de identidad del cliente.
- El backend puede ejecutarse como root (`installer/dylanos-installer/native/main.py:42-58`).

**Impacto**

Las protecciones actuales impiden que una página web normal use la API como origen forastero o con DNS rebinding, lo cual es positivo. Sin embargo, **cualquier proceso local sin privilegios** que pueda abrir un socket a loopback y enviar un `Host` local puede solicitar `POST /api/install` o `/api/reboot`. La primera ruta valida el disco y el usuario, pero la segunda puede provocar un reinicio del sistema. La API es privilegiada porque el backend puede tener root.

**Recomendación**

Añadir un secreto aleatorio de un solo uso, generado por el backend y entregado al frontend por un canal local protegido (por ejemplo, un socket Unix o un descriptor heredado), y exigirlo en todas las operaciones mutantes. Como mínimo, usar un token en un directorio runtime con permisos `0700`, comprobar su procedencia y permisos, eliminarlo al cerrar y proteger `/api/reboot`. Preferiblemente, separar el frontend sin privilegios de un helper root con Polkit.

**Prioridad**: P0/P1 — antes de otro build con privilegios.

### H-02 — 🔴 El Workspace sigue abriendo el monitor upstream

**Evidencia**

- `apps/workspace/backend.py:241-251` registra `plasma-systemmonitor` como app conocida.
- `apps/workspace/backend.py:269-279` mapea `monitor` a `["plasma-systemmonitor"]`.
- `packages/default/packages.list:88` instala `plasma-systemmonitor`.
- `scripts/stage.py:397-400` elimina sus `.desktop`, pero no el binario ni el paquete.
- El producto nativo `dylanos-process` sí se compila e instala (`scripts/build.sh:271-297`) y posee su propio desktop ID.

**Impacto**

El acceso “Monitor” abre una aplicación que el staging pretende ocultar, mientras la app oficial no es la ruta de usuario. Esto duplica la función, aumenta el tamaño de la ISO y contradice el contrato “una sola app por función”. También puede romper la expectativa de integración, app ID y acciones propias de `dylanos-process`.

**Recomendación**

Cambiar el Workspace a `dylanos-process`, retirar el paquete `plasma-systemmonitor` cuando no aporte una dependencia real, actualizar los contratos de pruebas y documentar la decisión. Si el monitor upstream se conserva como fallback, debe existir una lista explícita de dependencias y una regla de detección, no ser el camino predeterminado.

**Prioridad**: P1.

### H-03 — 🔴 La ISO puede construirse sin el navegador oficial pese a fijarlo en el dock

**Evidencia**

- `scripts/build.sh:47-61` trata el payload de DylanOS Browser como opcional y continúa si no existe.
- `scripts/stage.py:314-326` solo instala `org.dylanos.browser.desktop` si el binario ya está presente.
- `scripts/stage.py:634-639` deja Firefox ESR como default MIME global.
- `apps/com.dylanos.dock/contents/ui/main.qml:76-85` fija siempre `applications:org.dylanos.browser.desktop` y afirma que todos los IDs existen.
- `AGENTS.md:91-95` y `docs/architecture.md:225-240` describen DylanOS Browser como navegador predeterminado.
- `.github/workflows/build.yml` y `release.yml` no construyen ni publican un candidato Browser antes de `scripts/build.sh`.

**Impacto**

Una build verde puede producir una imagen sin DylanOS Browser, con Firefox como default y un pin del dock dirigido a un `.desktop` inexistente. Es una ruptura del contrato de producto y una falsa señal de éxito en CI/release.

**Recomendación**

Elegir explícitamente una política:

1. **Browser obligatorio para release (recomendado):** hacer que `build.sh` falle si falta el candidato verificado, generar el candidato en CI/release o consumir un artefacto firmado; y purgar Firefox ESR.
2. **Browser opcional solo para desarrollo:** separar un perfil `dev` de release, no fijar el browser en el dock cuando no exista y documentar que la ISO de release nunca se construye así.

Añadir un test de release que compruebe presencia de `org.dylanos.browser.desktop`, default MIME, binario y ausencia de Firefox ESR.

**Prioridad**: P0/P1 — define la identidad de la release.

### H-04 — 🟡 El greeter real busca el catálogo en una ruta que no se instala

**Evidencia**

- `scripts/stage.py:27` instala el catálogo en `/usr/share/dylanos/login-manager/catalog/`.
- `apps/dylanos-login-manager/host/datos_sistema.py:26,46-55` usa por defecto `/usr/share/dylanos/login-manager/catalogo.json` (sin `catalog/`) y después intenta una ruta relativa al checkout.
- `apps/dylanos-configuration/src/services/LoginManagerService.cpp:35,223-239` sí usa `/usr/share/dylanos/login-manager/catalog/catalogo.json`.
- En el host instalado, el primer fallback no coincide y el segundo apunta al checkout, que no existe.

**Impacto**

`Host.catalog` queda vacío en el greeter instalado. Las pruebas pasan porque validan el catálogo fuente y el staging por separado, pero no detectan el contrato roto entre ruta instalada y ruta consumida. Hoy el tema usa principalmente `ajustes`, por lo que el síntoma puede ser indirecto; a futuro, el catálogo deja de ser una fuente válida.

**Recomendación**

Definir una constante compartida o copiar el catálogo a la ruta consumida. Añadir un test end-to-end de staging que ejecute `datos_sistema.leer_catalogo()` contra el árbol staged y confirme 18 widgets y 12 atajos.

**Prioridad**: P1.

### H-05 — 🟡 Las fotos de perfil publicadas quedan legibles por cualquier usuario

**Evidencia**

- `apps/dylanos-login-manager/helper/dylanos-login-helper.py:149-168` copia `~/.face` a `/var/lib/dylanos/login-manager/fotos/<usuario>`.
- El helper aplica `os.chmod(destino, 0o644)` y deja el directorio del staging en `0755` (`scripts/stage.py:98-102`).
- El comentario del código dice que el archivo debe ser “legible por el greeter y por nadie más”, pero `0644` permite lectura por todos los usuarios.

**Impacto**

Las imágenes de perfil no son un secreto fuerte, pero son datos personales que no deberían quedar expuestos a cualquier cuenta del sistema. La contradicción entre comentario y permisos hace fácil perpetuar el acceso amplio.

**Recomendación**

Usar `0640`, asignar el grupo `sddm` y mantener el directorio en `0750`; si se necesita acceso directo desde el greeter, conservar ese único camino privilegiado. Añadir un test que compruebe modo y grupo.

**Prioridad**: P2.

### H-06 — 🟡 El instalador conserva una superficie `shell=True` en rutas con privilegios

**Evidencia**

- `installer/dylanos-installer/backend/server.py:73-94` implementa `run_cmd`, `run_quiet` y `run_capture` con `subprocess.run(..., shell=True)`.
- Las entradas que llegan al instalador incluyen hostname, fullname, etiquetas de partición y argumentos de herramientas; muchas se interpolan en comandos con `shlex.quote`, pero no todas las rutas están centralizadas ni cubiertas por una política de argumentos.

**Impacto**

La mayoría de comandos observados está correctamente entrecomillado y el código valida el disco y el usuario, por lo que no se confirmó una inyección explotable concreta. Aun así, `shell=True` amplía la superficie de un componente root y hace más fácil que una futura modificación introduzca metacaracteres, expansión accidental o inyección de entorno.

**Recomendación**

Migrar progresivamente a arrays de argv (`subprocess.run([program, *args])`) sin shell, empezando por `mkfs`, `parted`, `blkid`, `chroot` y `useradd`. Mantener `shlex.quote` solo como defensa adicional donde sea imprescindible.

**Prioridad**: P2.

### H-07 — 🟡 El Login Manager usa un temporal predecible y un shell elevado

**Evidencia**

- `apps/dylanos-configuration/src/services/LoginManagerService.cpp:200-219` crea `/tmp/dylanos-login-XXXXXX.json` como nombre literal, lo abre y después invoca `pkexec /bin/sh -c "install -m 644 <temporal> <ruta>"`.
- No se usa `QTemporaryFile`, `mkstemp` ni validación de symlink/propietario del temporal.

**Impacto**

El nombre no se sustituye por un sufijo aleatorio y la escritura no es atómica. Un atacante local que pueda anticipar la ruta podría alterarla entre la escritura y `pkexec`. Además, el shell no es necesario para copiar un archivo.

**Recomendación**

Usar `QTemporaryFile` con permisos `0600` y permisos de directorio runtime, o un helper root que reciba el JSON por stdin y valide el destino. Ejecutar `install` directamente como argv, sin `/bin/sh -c`.

**Prioridad**: P1.

### H-08 — 🟡 Configuration puede bloquear el hilo QML con consultas del sistema

**Evidencia**

- `apps/dylanos-configuration/src/services/SystemService.cpp:55-80` usa `QProcess::waitForFinished` de forma síncrona.
- `audio()` ejecuta varios `pactl` (`SystemService.cpp:831-847`), `network()` ejecuta varios `nmcli` (`SystemService.cpp:892-936`) y `bluetooth()` ejecuta un `bluetoothctl info` por dispositivo (`SystemService.cpp:976-1008`).
- Las páginas llaman estos getters desde `Component.onCompleted`/`refresh()` en el hilo QML, por ejemplo `apps/dylanos-configuration/qml/pages/NetworkPage.qml:13-15`.

**Impacto**

Si PipeWire, NetworkManager o BlueZ responden lento o están bloqueados, la ventana de Configuration puede congelarse hasta el timeout. En Bluetooth, el coste es lineal con el número de dispositivos emparejados.

**Recomendación**

Mover las lecturas potencialmente lentas a un worker asíncrono y publicar resultados con señales. Agrupar las consultas de audio y red en menos invocaciones; cachear la respuesta de `bluetoothctl info` y limitar los campos solicitados.

**Prioridad**: P1.

### H-09 — 🟡 El monitor del Workspace recorre todos los procesos cada 2,5 segundos

**Evidencia**

- `apps/workspace/backend.py:359-397` llama `psutil.process_iter([... "memory_info"])` y calcula RSS para cada proceso.
- `apps/workspace/backend.py:63-65,260-266` programa esta actualización cada 2,5 s.

**Impacto**

En equipos con muchos procesos, acceder a `/proc` y obtener `memory_info` de todos ellos puede producir picos de CPU/IO y pausas. El Workspace ya tiene una app nativa de monitor; mantener dos muestreadores distintos duplica trabajo.

**Recomendación**

No enumerar todos los procesos en el Workspace: mostrar solo agregados del sistema o delegar el detalle a `dylanos-process`. Si se conserva, reducir frecuencia, cachear identificadores y calcular RSS con menor frecuencia.

**Prioridad**: P2.

### H-10 — 🟡 Documentación activa con contratos Browser/Process divergentes

**Evidencia**

- `docs/architecture.md:225-240` dice que DylanOS Browser es predeterminado y que Firefox ESR se elimina.
- `docs/guia-de-uso.md:29-42` todavía describe Browser como “fase de preparación” y Process como KSysGuard/`ksystemstats`.
- `docs/README.md:19` dice que Browser “todavía no está integrado al build/ISO”, mientras `apps/dylanos-browser/README.md:14-16` afirma que la ISO 1.1 pre-beta lo integra.
- `docs/optimization.md:47-55` describe todavía el dashboard histórico como métrica del escritorio, aunque staging lo elimina.

**Impacto**

Las fuentes activas dan respuestas incompatibles para toma de decisiones, soporte y onboarding. En particular, un mantenedor puede construir una release Firefox o interpretar que el Browser ya está integrado cuando el CI no genera su payload.

**Recomendación**

Elegir el estado canónico de la release y propagarlo a `docs/README.md`, `docs/architecture.md`, `docs/guia-de-uso.md`, `docs/optimization.md`, README de Browser y `AGENTS.md`. Añadir tests de documentación para afirmaciones operativas de Browser/Process, no solo para enlaces y frases retiradas.

**Prioridad**: P1.


### H-11 — 🟡 El conteo de páginas de Configuration está obsoleto

**Evidencia**

- `apps/dylanos-configuration/qml/pages/` contiene 20 archivos QML de página.
- `apps/dylanos-configuration/qml/Main.qml:53-74` declara 20 rutas navegables.
- `apps/dylanos-configuration/README.md:24-27` describe 16 rutas base más Crimson Glass, Gaming e IoT, pero omite Pantalla de acceso al contar/separar las rutas.
- `docs/architecture.md:105-110` y `AGENTS.md:18` siguen hablando de 16 páginas base.
- `scripts/check.sh:35-59` carga las seis páginas del Workspace y la galería de widgets, pero no instancia todas las rutas QML de Configuration.

**Impacto**

La documentación y la cobertura de QA subestiman la superficie de Configuration. Una ruta nueva puede compilar y pasar pruebas estáticas sin ser cargada realmente en modo offscreen, y el personal de soporte no dispone de una lista fiable.

**Recomendación**

Definir una lista canónica de rutas, derivar de ella la navegación, el `Loader`, el CMake y la QA. Añadir a `scripts/check.sh` una instanciación offscreen de todas las páginas de Configuration, con stderr limpio.

**Prioridad**: P1.

### H-12 — 🟡 Dispersión de tokens y colores fuera de la paleta oficial

**Evidencia**

- Configuration contiene 56 colores literales únicos (123 usos); Workspace, 74; Spotlight, 22.
- Hay valores cercanos pero no idénticos al rojo oficial (`#d4202f` aparece 16 veces en Configuration, mientras el token oficial es `#DC143C`).
- `apps/dylanos-configuration/qml/Main.qml:54-73` fija colores de navegación locales en vez de tokens semánticos.
- `apps/dylanos-configuration/qml/pages/PersonalizationPage.qml:131-202` mezcla colores de preview, tonos de estado y la paleta oficial.
- La regla de tokens estrictos solo se aplica a `apps/dylanos-widgets*`, no a Configuration, Workspace o Spotlight.

**Impacto**

La identidad se ve consistente en las piezas revisadas, pero pequeñas divergencias de rojo, superficies y estados producen banding, contraste desigual y trabajo manual al cambiar el tema. El riesgo aumenta con colores de ocho dígitos, cuyo orden Qt `#AARRGGBB` ya ha causado bugs anteriormente.

**Recomendación**

Crear tokens semánticos compartidos (`accent`, `surface`, `border`, `success`, `warning`, `danger`, `previewDark`, etc.) y sustituir literales en los componentes propios. Añadir un test que rechace colores fuera de tokens en QML de producto, con excepciones explícitas para previews y gradientes.

**Prioridad**: P2.

### H-13 — 🟡 El toggle de Crimson Glass escribe un perfil distinto y no respaldable

**Evidencia**

- `apps/dylanos-configuration/src/services/SystemService.cpp:650-712` ofrece `setGlassEnabled()` y escribe directamente `kwinrc`.
- En `SystemService.cpp:663-667` fija `BlurStrength=15`, mientras el perfil canónico del proyecto usa blur 7 y ruido 4 (`AGENTS.md:65-67`; `docs/architecture.md:56-67`).
- Ese camino no crea el respaldo por clave que sí exige el servicio principal `CrimsonGlassService` (`apps/dylanos-configuration/src/services/CrimsonGlassService.cpp`).
- `apps/dylanos-configuration/qml/pages/PersonalizationPage.qml:236-250` llama directamente a `System.setGlassEnabled()`.

**Impacto**

El mismo control visible “Crimson Glass” depende de dos implementaciones incompatibles. El toggle puede dejar blur 15, no guardar el estado previo y no respetar el perfil general conservador. La recuperación tras desactivar o cambiar el acabado no es fiable.

**Recomendación**

Dejar `CrimsonGlassService` como única autoridad para activar/desactivar el acabado y respaldar/restaurar cada clave. Si se conserva `SystemService`, debe delegar en ese servicio y usar blur 7/ruido 4 por defecto. Añadir tests de integración para ambos toggles y para restauración.

**Prioridad**: P1.

### H-14 — 🟡 Los árboles históricos vendorizados ensanchan la superficie de apps activas

**Evidencia**

- `apps/dylanos-process/legacy/` contiene 242 archivos y conserva el upstream de Plasma System Monitor, mientras la app actual es Rust/Qt propia.
- `apps/archivos/` y `apps/com.dylanos.dashboard/` siguen en el árbol aunque staging no los envía.
- El repositorio registra 4.902 archivos versionados; el Browser aporta 2.652 y la Store 787.

**Impacto**

Búsquedas, revisiones de seguridad y auditorías producen falsos positivos y confunden la fuente de verdad. `AGENTS.md` marca `apps/archivos/` como histórico, pero `docs/README.md` sigue enlazando el README del dashboard como guía actual.

**Recomendación**

Conservar la procedencia donde sea necesaria, pero mover históricos a un directorio inequívoco (`archive/` o tags), excluirlos de búsquedas/staging y marcar sus README como archivo. No reescribir ni borrar `previews/` ni documentos históricos; el objetivo es separar código muerto de producto vigente.

**Prioridad**: P2.

### H-15 — 🟡 Dependabot no cubre el árbol npm de DylanOS Browser

**Evidencia**

- `.github/dependabot.yml:8-12` solo declara npm para `installer/dylanos-installer`.
- `apps/dylanos-browser/` contiene su propio `package.json`/`package-lock.json` y una superficie de herramientas/servicios mucho mayor.
- `apps/dylanos-browser/README.md:38-52` ya exige `npm audit --omit=dev`, pero esa comprobación no aparece en el workflow principal.

**Impacto**

Las actualizaciones de seguridad del toolchain Browser no se gestionan de forma centralizada como las del instalador. El fork vendorizado ya exige controles propios, pero depender únicamente de una ejecución manual aumenta el riesgo de retraso.

**Recomendación**

Añadir el directorio Browser a Dependabot y un job de CI no privilegiado que ejecute `npm audit --omit=dev` y los contratos de DylanOS. Si el lockfile upstream no es compatible con Dependabot, documentar una actualización interna controlada.

**Prioridad**: P2.

### H-16 — 🟡 La documentación del instalador describe un fallback simulado ya retirado

**Evidencia**

- `installer/dylanos-installer/docs/README.md:34-38` y `docs/guia-de-uso.md:63-67` dicen que el frontend puede iniciar una barra simulada si falla el backend.
- `installer/dylanos-installer/src/screens/InstallationScreen/index.tsx:69-97` mantiene polling y, ante error, informa que **no** se mostró una finalización simulada.
- `scripts/tests/test_installer_frontend.py:10-12` prohíbe precisamente `startSimulatedInstallation`.
- La tabla de pasos aún se llama `mockInstallationSteps` (`installer/dylanos-installer/src/data/mockInstallation.ts`), aunque sus etiquetas se usan para representar fases reales.

**Impacto**

El documento induce a buscar un fallo que ya no existe y puede hacer que soporte intente diagnosticar una simulación como si fuera un bug runtime. El nombre mock también confunde la frontera entre datos de presentación y estados reales.

**Recomendación**

Actualizar la documentación para decir que el fallback termina en error y nunca simula éxito. Renombrar `mockInstallationSteps` a `installationPhases` o separar etiquetas visuales de datos mock.

**Prioridad**: P2.





### H-17 — 🟢 El progreso de extracción recorre todo el target cada tres segundos

**Evidencia**

- `installer/dylanos-installer/backend/server.py:1115-1130` inicia un monitor de progreso.
- `installer/dylanos-installer/backend/server.py:117-124` llama `dir_size_bytes()`, que ejecuta `du -sb /target` completo cada tres segundos.

**Impacto**

En una imagen grande, `du` recorre repetidamente el árbol que está creciendo. Esto añade E/S y competencia con `unsquashfs`, aunque el progreso visual ya puede estimarse por bytes extraídos.

**Recomendación**

Usar la salida de `unsquashfs` o un contador de bytes propio, o limitar `du` a una muestra espaciada y acotada. No es un problema de correctitud, sino de coste innecesario durante la fase más larga.

**Prioridad**: P3.

### H-18 — 🟢 Componentes QML extensos y colores fijados localmente

**Evidencia**

- `apps/dylanos-app-center/qml/Main.qml` contiene la mayor parte de la UI y muchos colores/medidas locales.
- `apps/dylanos-spotlight/qml/Main.qml` y `apps/workspace/qml/Main.qml` hacen lo mismo.
- El proyecto ya tiene `apps/dylanos-widgets-lib/WidgetTokens.js` y `Theme.qml` en Configuration, pero no un contrato de tokens común para todas las apps Python/QML.

**Impacto**

Los componentes pequeños son legibles, pero cada app mantiene su propia micro-paleta, radios y espaciado. Una actualización de marca exige revisar varios árboles y aumenta la probabilidad de contraste inconsistente.

**Recomendación**

Definir un paquete de tokens ligero y compartible por las apps Python/QML, sin introducir un singleton QML complejo. Empezar por radios, espaciado, superficies, bordes, estados y tipografía; dejar los colores de previews como excepciones.

**Prioridad**: P3.

### H-19 — 🟢 Dependencias Python de QA no están fijadas por versión

**Evidencia**

- `.github/workflows/lint.yml:18-20` instala `apps/workspace/requirements-dev.txt`.
- El CI usa Python 3.12 (`lint.yml:16`), mientras el host auditado usa Python 3.13.
- El staging y varias apps dependen de PySide6 6.8.x y psutil.

**Impacto**

La suite pasó en este host, pero el resultado puede variar entre Python 3.12/3.13 y versiones transitivas. Para un producto pre-beta esto no es bloqueante, aunque conviene fijar el entorno de referencia.

**Recomendación**

Fijar versiones y hashes en un lockfile de QA, documentar la matriz soportada (Debian 13/Python 3.13/PySide6 6.8) y ejecutar el mismo lockfile en CI y Docker.

**Prioridad**: P3.

### H-20 — 🟢 El PID del instalador vive en una ruta global predecible

**Evidencia**

- `installer/dylanos-installer/native/main.py:30-32,75-89` escribe `/tmp/dylanos-installer-gui.pid`.
- `installer/dylanos-installer/backend/server.py:32-35,97-115` lo lee y envía `SIGTERM`/`SIGKILL` al PID indicado.

**Impacto**

Otro proceso local que consiga escribir ese archivo podría hacer que el backend root intente cerrar un proceso ajeno. La comprobación existente evita PID <= 1 y el propio PID, pero no valida el ejecutable/propietario del proceso.

**Recomendación**

Mover el archivo a `XDG_RUNTIME_DIR`, validar propietario y `/proc/<pid>/exe`, y usar un socket/proc handle en lugar de una señal basada solo en PID.

**Prioridad**: P3.

## Controles positivos y sólidos

Estos puntos no requieren acción inmediata, pero conviene preservarlos:

- 🟢 **Staging explícito e idempotente en su mayoría:** `scripts/stage.py` rechaza `/`, el checkout y sus ancestros, limpia artefactos obsoletos, preserva preferencias existentes y restaura permisos legibles.
- 🟢 **Defensa del instalador:** valida que el destino sea un bloque enumerado por `lsblk`, excluye el medio live, impide instalar sin root, revalida el plan manual y pasa las contraseñas por stdin.
- 🟢 **Explorer real:** usa KIO, `KFilePlacesModel`, `KIO::FileUndoManager` y operaciones con comprobaciones de destino; no simula un gestor de archivos.
- 🟢 **Store real:** `dylanos-store` usa libdiscover/PackageKit/Flatpak; el backend Dummy está separado y documentado, y el build purga las dependencias de desarrollo.
- 🟢 **Login Manager con PAM real:** la contraseña no se valida en JavaScript; el host habla SDDM y delega la autenticación al daemon.
- 🟢 **QA transversal fuerte:** la suite verifica staging, desktop IDs, permisos, caché de AppStream, purgas, perfiles, QML, widgets, Browser y staging repetido.
- 🟢 **Contrato de build reproducible:** el payload Browser tiene manifiesto SHA-256 y el ISO vuelve a verificarlo antes de instalar el `.deb`.

## Plan de remediación recomendado

### Iteración 1 — seguridad y contratos de release

1. Proteger las operaciones mutantes del instalador con autenticación de cliente (H-01).
2. Restringir el modo de las fotos de perfil (H-05).
3. Resolver la política Browser de release y hacer que CI/build la haga verificable (H-03).
4. Sustituir el monitor upstream por `dylanos-process` en Workspace y actualizar paquetes (H-02).
5. Sustituir el temporal y shell elevado del Login Manager (H-07).

### Iteración 2 — runtime y QA

1. Corregir la ruta del catálogo instalado (H-04).
2. Unificar el toggle de Crimson Glass y su recuperación (H-13).
3. Mover consultas lentas de Configuration fuera del hilo QML (H-08).
4. Instanciar las 20 rutas de Configuration en QA y unificar su lista canónica (H-11).
5. Reducir el muestreo duplicado del Workspace (H-09).

### Iteración 3 — calidad de producto y mantenimiento

1. Consolidar tokens visuales (H-12, H-18).
2. Sincronizar documentación Browser/Process/instalador (H-10, H-16).
3. Separar históricos y ampliar Dependabot/CI del Browser (H-14, H-15).
4. Migrar los comandos del instalador a argv sin shell (H-06).
5. Fijar dependencias y optimizar el progreso de extracción (H-17, H-19, H-20).

## Limitaciones y notas de interpretación

- No se halló una inyección de comandos explotable concreta en el instalador; H-06 es hardening de una superficie root, no una vulnerabilidad confirmada.
- No se evaluó la seguridad del motor Gecko/Zen línea por línea; sí se revisó su cadena de build, manifiesto, permisos de paquete, defaults e integración CI.
- Las dos capturas de fidelidad del Login Manager fueron omitidas por falta de Playwright/Chromium. El resto de sus 25 tests pasó.
- La QA visual de Plasma, el arranque X11/Wayland, la instalación sobre disco real y el comportamiento en hardware requieren el chroot/VM/QEMU y no se sustituyen con pruebas estáticas.
- El informe refleja el commit indicado más los cambios locales ya presentes. No se atribuyen a esta auditoría los archivos modificados o no versionados preexistentes.
