# DylanOS Configuration

Unica aplicacion de configuracion visible en DylanOS Crimson. Basada en la
arquitectura de KDE System Settings (modulos KCM + kcmshell) con un frontend
Qt6/QML que replica el prototipo previews/DylanOS configuration.

## Arquitectura

- src/main.cpp: CLI (--page, --smoke, --screenshot, --apply-crimson-glass,
  --headless) y registro de los servicios System y CrimsonGlass.
- src/services/SystemService: puente con el sistema real (ver tabla siguiente).
- src/services/CrimsonGlassService: preferencias validadas, deteccion de
  capacidades, respaldo por clave y adaptadores KWin/Plasma/Qt/GTK.
- src/services/GamingService: catálogo de 20 aplicaciones, detección de
  hardware, instalación PackageKit/Flathub y perfiles Gaming reversibles.
- src/services/IoTService: catálogo IoT, perfiles, inventario visible de puertos serie, sondeo TCP local de servicios y preferencias reversibles sin privilegios.
- src/services/LucideProvider: proveedor image://lucide que recolorea los SVG
  Lucide de assets/icons/ en tiempo de ejecucion.
- qml/Theme.qml: tokens visuales alineados con el Crimson oficial #DC143C / #FF4565 / #A50F2E, radios, superficies
  glass, modo oscuro/claro detectado de kdeglobals con QFileSystemWatcher).
- qml/components/: IconTile, Toggle, Slider, Select, Segmented, Tabs,
  Group/Panel/Row, Badge, Dialog, EmptyState, ErrorBanner, Meter, Toast...
  equivalentes 1:1 a src/components/ui.tsx del prototipo.
- qml/pages/: las 20 rutas del prototipo (System, About, Personalization,
  Network, Bluetooth, Apps, Accounts, DateTime, Privacy, Power, Accessibility,
  Updates, Display, Sound, Notifications, Storage, CrimsonGlass, Gaming, IoT,
  LoginManager).

## Funciones reales vs. delegadas

- Sistema / Acerca de: datos reales (/proc, /sys, os-release, QStorageInfo);
  Wi-Fi, Bluetooth y modo oscuro se cambian desde las fichas rápidas.
- Personalizacion: tema oscuro/claro, acento y fondo reales; iconos, fuentes,
  look-and-feel y escritorio abren sus KCM nativos.
- Crimson Glass: tema Plasma/Aurorae, efectos KWin, GTK 3/4, perfil dinamico
  por usuario, bajo consumo y recuperacion de la configuracion anterior.
- Red: Wi-Fi on/off, buscar redes, conectar, olvidar y detalles de la conexion
  (IP, puerta de enlace, DNS, MAC) reales con nmcli; VPN/proxy abren
  kcm_networkmanagement.
- Bluetooth: encendido, buscar y emparejar (pair + trust + connect),
  conectar/desconectar, bateria y olvidar reales (bluetoothctl).
- Sonido: volumenes, silencio, dispositivos y prueba de altavoces reales
  (pactl, pw-play/paplay); mezclador por aplicacion en kcm_pulseaudio.
- Pantalla: brillo (DBus powerdevil), luz nocturna (kwinrc [NightColor]) y
  resolucion, frecuencia, escala y orientacion por monitor con kscreen-doctor;
  cada cambio de modo se revierte solo a los 15 s si no se confirma.
- Energia: perfil (powerprofilesctl), bateria y su salud (/sys), apagado de
  pantalla, suspension, tapa y boton de encendido (powerdevilrc + refreshStatus).
- Hora e idioma: NTP, zona horaria (todas, con buscador) y hora manual con
  timedatectl, asincronos (polkit no congela la ventana).
- Aplicaciones: instaladas reales (XDG) y predeterminadas (xdg-settings/mime).
- Cuentas: usuario, rol (grupo sudo/wheel) y foto (~/.face o AccountsService)
  reales; contraseña y foto en kcm_users; bloquear y cerrar sesion.
- Privacidad: bloqueo de pantalla (kscreenlockerrc + configure por DBus),
  camaras en uso (/proc/*/fd), microfono en uso (pactl source-outputs) y su
  silencio, historial de actividad (kactivitymanagerd) y KDE User Feedback.
- Notificaciones: No molestar, posicion, duracion, sonidos, baja prioridad,
  progreso y contadores en plasmanotifyrc (--notify, aplicado al momento).
- Accesibilidad: lupa (efecto zoom de KWin), reducir movimiento
  (AnimationDurationFactor), tamaño del puntero, teclas especiales y campana
  visual (kaccessrc + kaccess); Orca solo si esta instalado.
- Actualizaciones: paquetes pendientes reales (apt list --upgradable), fecha de
  la ultima comprobacion, DylanOS Store (--mode Update), unattended-upgrades y
  copias de seguridad con Kup (kcm_kup).
- Almacenamiento: todos los discos montados, tamaño real de papelera y cache de
  APT (du), vaciado con confirmacion y aviso de poco espacio.

Ningun control simula exito: cada accion asincrona emite taskDone con el
resultado real y la pagina lo muestra; lo que no existe en el equipo se oculta
o se explica.

## Reglas de la interfaz

- audio()/network()/bluetooth() devuelven la cache: la pagina debe llamar a
  refresh*() al abrirse y escuchar audioChanged/networkChanged/bluetoothChanged.
- Dentro de un hijo, `state` es Item.state: usar siempre `root.state`.
- `font.pixelSize` es int: un 12.5 invalida la pagina entera al cargarla.
- Los botones de un Dlg van en `actions: [...]`.
- RowItem alinea sus controles a la derecha en una Row; DToggle, DSelect,
  DSegmented y DSlider muestran el cambio al momento y vuelven al valor real
  si el sistema no lo confirma (actionFailed o fin de `busy`).

## Duplicados eliminados

scripts/stage.py oculta con NoDisplay=true (sin borrar binarios ni KCM):
systemsettings.desktop, kdesystemsettings.desktop,
org.kde.plasma.settings.open.desktop, org.kde.kinfocenter.desktop,
org.gnome.Settings.desktop, xfce-settings-manager.desktop y
lightdm-settings.desktop. El dock y el workspace abren dylanos-configuration.

## Recursos

- Logo oficial: branding/logo.png se incrusta en el binario
  (qrc:/assets/logo.png); scripts/build.sh lo copia al arbol fuente.
- Icono de app: assets/dylanos-configuration.svg (maestro) y su variante PNG
  512 en hicolor (generada con rsvg-convert).

## QA

    cmake -S apps/dylanos-configuration -B /tmp/build-config -GNinja
    cmake --build /tmp/build-config
    QT_QPA_PLATFORM=offscreen ./build-config/dylanos-configuration --smoke
    QT_QPA_PLATFORM=offscreen ./build-config/dylanos-configuration --page crimson-glass --smoke
    ctest --test-dir /tmp/build-config --output-on-failure
    DYLANOS_PYTHON=/tmp/opencode/venv/bin/python bash scripts/check.sh

Arquitectura, compatibilidad y recuperacion: `docs/crimson-glass.md`.
