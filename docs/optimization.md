# Optimización de DylanOS e imagen ISO

## Objetivo y principio de seguridad

Reducir software que no aporta a la experiencia seleccionada sin eliminar
aplicaciones solicitadas, servicios necesarios, firmware, funciones del
instalador o componentes que aún tengan consumidores. La reducción debe ser
medible y pasar QA; un paquete no se quita solo por parecer grande o poco usado.

La raíz del sistema objetivo sigue siendo Debian 13 amd64. La compatibilidad de
otros sistemas anfitriones para compilar se gestiona aparte en
[build-hosts.md](build-hosts.md) y no cambia los paquetes incluidos en la ISO.

## Limpieza que ya realiza la construcción

`packages/default/packages.list` define la base funcional y las aplicaciones
predeterminadas. `scripts/build.sh`:

1. instala los paquetes de las listas por perfil;
2. compila e instala las aplicaciones propias;
3. purga las dependencias de desarrollo usadas solo para compilar la tienda;
4. elimina Dolphin, `dolphin-plugins` y KCalc, ya que DylanOS Explorer y la
   calculadora de DylanOS los sustituyen;
5. ejecuta `apt-get autoremove --purge` para retirar dependencias marcadas
   automáticamente que ya no necesite ningún paquete;
6. limpia la caché de APT antes de crear la ISO;
7. elimina los índices descargados de APT (`/var/lib/apt/lists/*`), que se
   regeneran con `apt-get update` cuando el usuario actualiza el sistema.

`--no-install-recommends` evita incluir paquetes recomendados que no estén
solicitados explícitamente o que no sean dependencias obligatorias. Los paquetes
enumerados en `packages/default/packages.list` continúan siendo explícitos y no
se eliminan por autoremove. El perfil `development` se conserva intacto; incluye
toolchain y herramientas para quien las necesita.

## Funciones que se conservan deliberadamente

No se eliminan del perfil base el navegador, DylanOS Console, herramientas de sistema,
red, sonido, Bluetooth, energía, utilidades de accesibilidad, firmware, runtime
de la tienda, componentes KDE/KIO usados por el explorador ni las herramientas
del instalador. Antes de proponer quitar cualquiera de esos paquetes hay que
identificar dependencias y probar las funciones afectadas en una ISO real.

Tampoco se cambia el fondo de pantalla ni el logo/identidad de DylanOS como
parte de esta optimización.

## Métricas reales de los widgets de escritorio

El escritorio usa **DylanOS Widgets** (plasmoides independientes): Reloj, Calendario y Clima son los tres del layout inicial; Recursos (RAM/CPU), Uptime y Almacenamiento están disponibles en la galería. Cada widget lee datos locales (`/proc`, `df`, `sysfs`) sin consultar servicios remotos ni inventar valores. El layout inicial no se crea desde `layout.js`; lo aplica una sola vez `scripts/dylanos-widget-layout` en sistema instalado (en live no pone nada).

## Comandos de validación

```bash
bash scripts/tests/test_packages.sh
python3 -m unittest scripts.tests.test_shell_contract
python3 -m unittest scripts.tests.test_desktop
make check PYTHON=.venv/bin/python
make build PROFILE=default
make iso
make test-iso
```

En hosts no Debian/Ubuntu, corre `make check`, `make build PROFILE=default`,
`make iso` y `make test-iso` dentro del builder según [build-hosts.md](build-hosts.md).
La prueba `make qemu-test` es una validación separada y solo debe darse por
completada cuando se ejecuta y se observa el escritorio en la VM. Los tests
estáticos y la construcción de ISO no prueban por sí solos el arranque.

## Cómo medir si la ISO se redujo

Antes y después de los cambios, registra:

- tamaño exacto de la ISO y checksum;
- cantidad de paquetes y tamaños (`dpkg-query` y `apt-get --no-install-recommends`);
- dependencias retiradas por `apt-get autoremove --purge` en el log;
- resultado de la batería de pruebas y de la instalación/arranque en VM.

Hasta disponer de builds comparables, no se debe afirmar un ahorro concreto de
megabytes. Las listas `packages/default/packages.list` y
`packages/development/packages.list` son el registro auditable de paquetes
explícitos; no retirar paquetes de esas listas sin documentar el motivo, el
reemplazo y las pruebas funcionales afectadas.

## Archivos modificados en la actualización del 2026-10-23

- `apps/com.dylanos.dashboard/contents/ui/main.qml`: CPU y disco locales, con
  barras de uso y una representación de 500 × 360.
- `themes/lookandfeel/org.dylanos.crimson/contents/layouts/org.kde.plasma.desktop-layout.js`: geometría inicial del widget a 500 × 360; conserva la ruta/configuración del wallpaper.
- `scripts/build.sh`: no instalar recommends y retirar solo dependencias
  automáticas huérfanas después de las purgas existentes.
- `scripts/tests/test_packages.sh`: asegurar las opciones de optimización y las
  purgas de dependencias.
- `scripts/tests/test_shell_contract.py` y `scripts/tests/test_desktop.py`:
  comprobar las nuevas métricas reales y el tamaño del widget.
- `docs/dylanos-shell.md`, `docs/README.md`, `README.md`: registro del diseño,
  índice y accesos a la documentación.
- `docs/optimization.md`: política, límites, comandos y métricas para comparar
  builds.

## Corrección de compilación validada en CI

El build necesita `desktop-file-utils` únicamente para generar la caché de aplicaciones de escritorio. Se instala temporalmente antes de `update-desktop-database` y se purga inmediatamente, antes de `autoremove`; no se conserva como paquete del sistema final. La batería de paquetes comprueba que exista tanto la instalación como la purga.

## Última medición disponible

La build automatizada `40030658295`, asociada al commit `98170f33566808ca5f9f5dc92c5468b6e174d166`, terminó con éxito en sus pasos `build`, `iso`, `test` y carga del artefacto. GitHub publicó `DylanOS-1.0-beta-amd64` con tamaño registrado de **2,268,807,947 bytes**. El run comprobó la estructura/checksum según `scripts/test.sh`; **no ejecutó QEMU ni valida el arranque o la sesión gráfica**.

Como referencia, otro artefacto anterior (`40024259258`, commit `1e1323bf1d912583b209bdfb2111ea1a24b3230a`) registró 3,195,313,060 bytes. Son builds de commits distintos y no hay una comparación controlada de manifiestos/logs de paquetes que permita atribuir la diferencia a `--no-install-recommends` o `autoremove`; por eso no se presenta como ahorro causado por la optimización. La nueva build del commit que corrige el cálculo de CPU debe medirse por separado cuando termine.

## Limpieza de índices APT (2026-10-24)

El build ejecuta `rm -rf /var/lib/apt/lists/*` al final del chroot, después de completar instalaciones, purgas y `autoremove`. Se retiran solo índices de repositorio descargados: APT los reconstruye en la próxima actualización mediante `apt-get update`; no son paquetes ni datos del usuario. La prueba `scripts/tests/test_packages.sh` verifica que la operación exista y ocurra después de `autoremove`. El ahorro exacto queda pendiente de medir con la nueva ISO; `apt-get clean` y esta limpieza actúan sobre datos distintos.

## Aceleración de compilación de ISO (2026-10-24)

- `scripts/build.sh` concatena las listas explícitas de cada perfil y las instala en una transacción APT, evitando resolver/configurar por separado cada lista. Mantiene los mismos paquetes declarados y `--no-install-recommends`.
- Las cuatro aplicaciones C++ compilan con hasta 4 trabajos (o menos si hay menos núcleos). Puede limitarse con `DYLANOS_BUILD_JOBS=2 bash scripts/build.sh` o `make build BUILD_JOBS=2`; el script limita valores superiores a los núcleos disponibles. Usa un valor menor si el host tiene poca memoria.
- `make iso-validated PROFILE=development` ejecuta en secuencia build, generación de ISO y validación de estructura/checksum. `RESUME=1` reanuda un chroot existente.
- La aceleración es una optimización esperada, no una cifra de tiempo garantizada: se debe comparar con builds del mismo runner y perfil. La ejecución de `scripts/build.sh`, `scripts/iso.sh` y `scripts/test.sh` también depende de CI.

### Qué se quita para reducir la imagen

- Se purgan `dolphin`, `dolphin-plugins` y `kcalc`; sus funciones se cubren con DylanOS Explorer y DylanOS Calculator.
- Se purgan los paquetes `-dev` usados exclusivamente para compilar DylanOS Store: `libflatpak-dev`, `libostree-dev`, `libappstreamqt-dev`, `libpackagekitqt6-dev`, `qcoro-qt6-dev`, `kirigami-addons-dev`, `libkirigami-dev`, `libkf6xmlgui-dev`, `libkf6idletime-dev`, `libkf6statusnotifieritem-dev`, `libkf6notifications-dev`, `libkf6crash-dev`, `libkf6dbusaddons-dev`, `libkf6archive-dev`, `qt6-svg-dev`, `libkf6iconthemes-dev` y `libkf6auth-dev`.
- `desktop-file-utils` se instala solo temporalmente para generar la caché de aplicaciones y se purga inmediatamente.
- `apt-get autoremove --purge` quita solo dependencias marcadas automáticas que ya no necesita ningún paquete explícito.
- `apt-get clean` borra archivos de paquetes descargados; `rm -rf /var/lib/apt/lists/*` borra índices de repositorio que se regeneran con `apt-get update`. Ninguno de esos dos pasos desinstala aplicaciones.
- No se borran las aplicaciones explícitas del perfil base, el navegador, la pila de red/sonido/Bluetooth, firmware, tienda/runtime, KIO ni componentes necesarios del instalador. El wallpaper permanece intacto.


## Reducción de espera del menú de arranque live (2026-10-24)

- `scripts/iso.sh` conserva el menú GRUB y sus dos opciones de arranque, pero
  reduce la espera automática de 10 a 3 segundos. La ISO live puede empezar
  a iniciar hasta 7 segundos antes si nadie selecciona una opción.
- El GRUB del sistema instalado ya está configurado con espera cero
  (`GRUB_TIMEOUT=0` y `GRUB_TIMEOUT_STYLE=hidden`); el menú live no controla
  ese arranque. No se modifican servicios, red, Bluetooth, sonido, firmware,
  Plymouth ni el initramfs sin una medición que demuestre que alguno añade una
  espera innecesaria.
- Esta mejora reduce únicamente la espera de GRUB en la ISO live; no es una
  medición de cuánto tarda el kernel, systemd, SDDM o Plasma. El test verifica
  el contrato del menú; una comparación real requiere arrancar la ISO nueva en
  QEMU/hardware, que debe reportarse por separado.


## Medición del arranque live en QEMU (2026-10-24)

- El workflow manual de build instala `qemu-system-x86` y, después de crear y
  validar la ISO, ejecuta `scripts/test-boot-qemu.sh`. El smoke test arranca el
  kernel/initramfs de esa misma ISO con QEMU TCG, captura el log serial (normalizando códigos ANSI de systemd) y exige
  `graphical.target` y el inicio de `sddm.service` antes del timeout. QEMU usa
  CPU virtual `qemu64` para evitar exponer instrucciones AVX no necesarias en
  una prueba de arranque software-emulada.
- El script informa el tiempo kernel→servicio SDDM en segundos. Esta métrica
  permite comparar builds equivalentes, pero no mide GRUB/firmware ni prueba
  el renderizado del greeter o la carga completa de Plasma. La reducción del
  timeout de GRUB live (10→3 s) sigue siendo una mejora separada.
- Dependencias: `qemu-system-x86` y `xorriso`; límite predeterminado 420 s,
  ajustable con `DYLANOS_QEMU_BOOT_TIMEOUT`.


### Resultado de la primera prueba QEMU (2026-10-24)

La ISO alcanzó `multi-user.target`, `graphical.target` y el log registró el
inicio de `sddm.service`, pero la prueba terminó por timeout porque systemd
emitió los marcadores con secuencias ANSI de color que el detector literal no
reconocía. El log también registra un segfault de `llvmpipe`; por tanto, ese
intento no se considera una medición aprobada ni prueba que el greeter se haya
renderizado. El detector ahora elimina secuencias ANSI, añade un margen de
tiempo y usa un CPU QEMU sin AVX explícito; el siguiente build debe confirmar
si el fallo gráfico desaparece y registrar el tiempo real.


## Ampliación vertical del Dashboard — 2026-10-24

La representación del plasmoid se amplía de 500 × 360 a 500 × 470 para alojar
el nuevo temporizador Pomodoro junto con el calendario y las métricas existentes.
El layout inicial de Plasma asigna la misma geometría a los perfiles nuevos; no
se modifica el wallpaper ni la geometría de perfiles existentes.


## Menos memoria auxiliar del Centro de Control (2026-10-24)

- El compacto y el desplegable comparten un único modelo de notificaciones
  Plasma, en vez de mantener dos modelos para la misma lista.
- Los temporizadores de sondeo de audio/brillo, Wi-Fi, tema y reproductor solo
  corren mientras el popover del Centro de Control está abierto. Al abrirlo, se
  refrescan los valores actuales; al cerrarlo, los temporizadores se detienen.
- No se quita ningún servicio ni aplicación base; se conserva la funcionalidad
  del panel cuando está abierto.
- Es una reducción concreta de objetos residentes del plasmoid y de consultas
  en reposo, no una cifra certificada de RAM total. Para cuantificar MiB hay que
  comparar la misma ISO, VM, sesión y estado de widgets antes/después (PSS por
  proceso y memoria `MemAvailable`), con varias mediciones repetidas.


## Perfil general de bajo consumo (2026-11-23)

- **Indexación acotada:** `configs/plasma/skel/baloofilerc` desactiva Baloo solo
  para perfiles nuevos. Spotlight lee `.desktop` y proyectos directamente y
  Explorer usa KIO; no hay consumidores de Baloo en el shell de DylanOS. El
  paquete y la posibilidad de reactivarlo desde KDE se conservan, al igual que
  las preferencias de usuarios existentes.
- **Compositor eficiente:** el skel usa `BlurStrength=7`, `NoiseStrength=4` y
  desactiva `slide`, `glide` y `slidingpopups`. Crimson Glass conserva el marco
  translúcido, pero sus valores iniciales coordinados son blur 40, reflejos 40,
  animaciones y efectos adicionales desactivados. En software sigue aplicando
  la degradación segura a material opaco sin blur.
- **Centro de Control:** `ControlCenterPanel.active` se enlaza a
  `Plasmoid.expanded`. La capa `MultiEffect` y las consultas Gaming/IoT solo
  funcionan con el desplegable abierto; no basta con `visible`, que es local al
  Item y puede permanecer verdadero dentro de un popup cerrado.
- **Sin recortes funcionales:** no se desactivan red, audio, Bluetooth, energía,
  accesibilidad, actualizaciones, KIO ni aplicaciones predeterminadas. Los
  cambios son reversibles y no instalan un daemon nuevo.
- **Validación:** 105 pruebas Python de documentación, tema/shell/staging y
  Configuration/contratos, más 15 pruebas C++ de Crimson Glass con Qt 6.8.2.
  La suite no privilegiada completa (unittest, staging y cargas QML) terminó OK;
  `plasmawindowed` quedó pendiente porque el kernel denegó los montajes sin sudo.
  No se afirma un porcentaje de ahorro de CPU/RAM: debe medirse en la misma sesión
  y bajo la misma carga.

## Especificación Ultra de recursos (2026-11-26)

Se fijan presupuestos medibles: ≤ 300 MB de RAM y ≤ 3 % de CPU/GPU en reposo;
≤ 200 MB de RAM, ≤ 3 % de CPU y ≤ 1 % de GPU por aplicación oficial en uso normal
(DylanOS Browser excluido). Una operación pesada puede excederlos de forma
temporal, pero debe volver al objetivo al terminar.

El instrumento es [`scripts/benchmarks/resource_benchmark.py`](../scripts/benchmarks/resource_benchmark.py):
lee `/proc` y `/sys`, informa RAM RSS/PSS, swap, CPU normalizada, GPU de sistema y
por proceso (`fdinfo`), disco y número de procesos, y escribe JSON y Markdown.
Cuando no existe una fuente real (GPU sin contador, latencia de UI, FPS) la
métrica se marca como no disponible; no se sustituye por cero.

La primera línea base, el método reproducible, el desglose del Store y las
acciones aplicadas están en [benchmarks/resource-budget.md](benchmarks/resource-budget.md).
Allí también se registra lo que aún falta: medir el reposo en la ISO instalada y
añadir sondas reales de latencia de UI y frame pacing.

Cambios de esta revisión, verificados por compilación en el chroot:

- Explorer: refresco de dispositivos por señales de `KFilePlacesModel`; el sondeo
  de 10 s desaparece y el de espacio libre pasa a 60 s.
- Configuration: la prueba de módulos KCM es asíncrona y ya no congela la UI.
- Configuration: corregida una declaración de `LoginManagerService` fuera de
  ámbito que rompía la compilación de `main.cpp`.
- Store: corregido `Colors.qml` (`SystemPalette` era hijo de un `QtObject`; el
  árbol compilaba pero la tienda no arrancaba).
- Store: la descripción larga se lee del backend al abrir la ficha en vez de
  retenerse para todo el catálogo (~1,8 MiB menos de mediana; la búsqueda sigue
  coincidiendo porque consulta `longDesc()`).
- Store: la ficha y las actualizaciones son reactivas a `Store.shelfVersion`;
  abrirlas por enlace directo ya no deja la vista vacía.
- Store: la descripción larga se renderiza como texto enriquecido, no como
  etiquetas `<p>` literales.

Queda pendiente el catálogo completo al arrancar (~2.600 apps), la descarga de
valoraciones ODRS que la UI no muestra, el contraste del destacado en modo claro
y el aborto de libostree con un remoto sin metadatos. Se documentan en la línea
base para no presentarlos como resueltos.

## Compositor X11 en la lista de paquetes (2026-12-08)

La sesión por defecto de la ISO es `plasmax11.desktop` (`etc/sddm.conf.d/10-dylanos.conf`),
pero la lista de paquetes solo incluía `kwin-wayland`, que llega como dependencia
de Plasma. Con instalación `--no-install-recommends`, el ISO arrancaba la sesión
X11 **sin ningún gestor de ventanas**: sin decoración, sin atajos y sin compositor.

`kwin-x11` pasa a `packages/default/packages.list` con el comentario que explica
el motivo, y `scripts/tests/test_packages.sh` comprueba que siga declarado. No se
añade `kwin-wayland` a mano: llega por dependencias y se conserva para poder
cambiar de sesión. Este paquete no empeora el consumo: en reposo solo se ejecuta
el compositor de la sesión activa.

## Medición en la ISO y correcciones (2026-12-11)

Se compiló la ISO y se midió dentro de la sesión real con
`scripts/benchmarks/session_benchmark.py`. El informe completo, las tablas por
proceso y por aplicación y el veredicto están en
[benchmarks/resource-budget.md](benchmarks/resource-budget.md). Resumen:

- **Reposo:** 1.240.842 KiB de RAM usada de media y 884,2 MiB de PSS sumado,
  frente a un presupuesto de 300 MB. `plasmashell` (338,5 MiB PSS) y
  `kwin_x11` (167,3 MiB) solos superan el límite. Es un límite **no
  alcanzable** con Plasma 6; no se presenta como conseguido.
- **CPU en reposo:** ~3,4 % del equipo en la meseta (4,981 % de media en la
  ventana), todavía por encima del 3 %. La medición es con `llvmpipe`.
- **Interfaz:** 78,05 FPS, 0,31 % de jank, p95 de fotograma 15,39 ms y bucle de
  eventos p95 0,27 ms. La UI no bloquea; GPU no se puede medir en QEMU.
- **Swap 0, disco 0 B/s** en la meseta.

### Por qué el escritorio quemaba CPU

El plasmoid Orbita (`apps/com.dylanos.orbita/contents/ui/main.qml`) tenía un
`Behavior on sweepAngle` por cada arco de los medidores. Cada cambio de valor
lanzaba una animación que repintaba la escena completa a la frecuencia del
compositor; con los sensores actualizándose cada 1,5 s, `plasmashell` gastaba
~105 % de un núcleo en reposo. Se eliminó el `Behavior`, se cuantizó el valor a
enteros y el consumo bajó a ~7 % de un núcleo. Verificado en la ISO: el
escritorio ocioso pasó de ~30 % a ~3,4 % del equipo.

La lección se aplicó también a DylanOS Process: el pulso infinito del pie de
estado (`StatusFooter.qml`) obligaba a repintar todo el fotograma y la app
gastaba ~265 % de un núcleo en reposo. Sin la animación, el coste es el de los
refrescos de 1,4 s. Una animación infinita en una ventana Qt Quick no es
gratuita: mantiene el renderizador activo aunque no cambie nada visible.

### Correcciones de arranque encontradas por la ISO

- **`SystemPalette` como hijo de `QtObject`.** Explorer y Process declaraban
  `SystemPalette { … }` dentro de un `QtObject` raíz. En Qt 6.8 es un error de
  compilación (el `QtObject` no tiene propiedad por defecto): el Explorer no
  abría en la ISO. Ahora es `readonly property SystemPalette systemPalette: …`,
  el mismo patrón que ya usaba el Store.
- **`/etc/shadow` ausente.** El staging no creaba el archivo si el chroot no lo
  traía, así que ningún inicio de sesión PAM podía funcionar; el autologin lo
  ocultaba. `scripts/stage.py` crea uno mínimo con `chmod 0640` y
  `scripts/tests/test_staging.py` lo comprueba.
- **Arranque X11 sin gestor de ventanas** (ver la sección anterior):
  `kwin-x11` añadido a la lista de paquetes.

### Palancas pendientes, ordenadas por impacto medido

1. `plasmashell`: 338,5 MiB PSS. El shell base ya supera el presupuesto.
2. Store: 322,4 MiB PSS con el catálogo real. Carga por páginas o bajo demanda.
3. `kwin_x11`: 167,3 MiB. Necesario para Crimson Glass.
4. `dylanos-store-notifier`: 42,0 MiB residentes; un timer de systemd de una
   sola ejecución lo retiraría del reposo.
5. `dylanos-reveal-daemon`: 33,0 MiB; podría ser un `oneshot` más el efecto de
   KWin.
6. Widgets del escritorio: cada uno añade objetos y bindings a `plasmashell`.

No se aplican las palancas 4–6 en esta revisión: cambian el ciclo de vida de
servicios y requieren su propia validación de arranque, actualizaciones y
revelación del escritorio. Se documentan para no presentarlas como resueltas.

