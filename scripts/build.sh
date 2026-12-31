#!/usr/bin/env bash
# Build in an isolated mount namespace; the host desktop is never modified.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$ROOT/work"
# shellcheck source=scripts/lib/lock.sh
. "$ROOT/scripts/lib/lock.sh"
VERSION="${DYLANOS_VERSION:-1.1.0-pre-beta}"
BROWSER_ARTIFACT="${DYLANOS_BROWSER_ARTIFACT:-$ROOT/apps/dylanos-browser/artifacts/phase-2/package}"
BROWSER_ARTIFACT_EXPLICIT=false
KERNEL_FLAVOR="${DYLANOS_KERNEL:-zen}"
if [[ -n "${DYLANOS_BROWSER_ARTIFACT:-}" ]]; then BROWSER_ARTIFACT_EXPLICIT=true; fi
for arg in "$@"; do
    case "$arg" in
        --version=*) VERSION="${arg#*=}" ;;
        --browser-artifact=*) BROWSER_ARTIFACT="${arg#*=}"; BROWSER_ARTIFACT_EXPLICIT=true ;;
        --kernel=*) KERNEL_FLAVOR="${arg#*=}" ;;
    esac
done
if [[ ! "$VERSION" =~ ^([0-9]+\.[0-9]+\.[0-9]+([+-][A-Za-z0-9.-]+)?|1\.0-beta)$ ]]; then
    echo "Versión DylanOS inválida: $VERSION" >&2
    exit 2
fi
if [[ ${1:-} != --inside && $EUID -eq 0 ]]; then
    echo "No ejecutes scripts/build.sh con sudo; el script eleva privilegios internamente." >&2
    echo "Usa: ./scripts/build.sh [--resume] [--minimal|--iot]" >&2
    exit 2
fi
CPU_COUNT="$(nproc 2>/dev/null || printf '2')"
DEFAULT_BUILD_JOBS="$CPU_COUNT"
if (( DEFAULT_BUILD_JOBS > 4 )); then DEFAULT_BUILD_JOBS=4; fi
BUILD_JOBS="${DYLANOS_BUILD_JOBS:-$DEFAULT_BUILD_JOBS}"
if [[ ${1:-} != --inside ]]; then
    # Asegurar exclusión antes de tocar permisos o el directorio de artefactos.
    dylanos_acquire_build_lock "$ROOT" "Ya hay una construcción en marcha."
    # La fase elevada puede haber dejado work/ propiedad de root en builds previos.
    mkdir -p "$WORK"
    WORK_OWNER="$(stat -c '%u' "$WORK")"
    if [[ "$WORK_OWNER" != "$(id -u)" || ! -w "$WORK" ]]; then
        sudo chown "$(id -u):$(id -g)" "$WORK"
    fi
    if [[ "$(stat -c '%u' "$WORK")" != "$(id -u)" || ! -w "$WORK" ]]; then
        echo "No se puede escribir en $WORK incluso tras corregir su propietario." >&2
        exit 1
    fi
    INSTALLER_TMP="$(mktemp -d "${TMPDIR:-/tmp}/dylanos-installer-dist.XXXXXX")"
    INSTALLER_TMP="$(cd -- "$INSTALLER_TMP" && pwd -P)"
    # shellcheck disable=SC2317 # Invoked by EXIT trap.
    cleanup_installer_tmp() { rm -rf -- "$INSTALLER_TMP"; }
    trap cleanup_installer_tmp EXIT
    # Empaquetar Browser si existe un candidato verificado. En su ausencia,
    # Firefox ESR mantiene operativo el navegador de la ISO.
    if [[ -d "$BROWSER_ARTIFACT" ]]; then
        python3 "$ROOT/apps/dylanos-browser/scripts/dylanos/package_payload.py" verify \
            --payload "$BROWSER_ARTIFACT" || {
            echo "El candidato de DylanOS Browser no pasó la verificación de integridad." >&2
            exit 1
        }
        BROWSER_ARTIFACT="$(cd -- "$BROWSER_ARTIFACT" && pwd -P)"
    elif [[ "$BROWSER_ARTIFACT_EXPLICIT" == true ]]; then
        echo "No existe el candidato solicitado de DylanOS Browser: $BROWSER_ARTIFACT" >&2
        exit 1
    else
        BROWSER_ARTIFACT=""
    fi
    DYLANOS_INSTALLER_DIST="$INSTALLER_TMP/dist" bash "$ROOT/scripts/build-installer.sh"
    sudo unshare --mount --propagation private bash "$0" --inside \
        "--jobs=$BUILD_JOBS" "--installer-dist=$INSTALLER_TMP/dist" \
        "--version=$VERSION" "--browser-artifact=$BROWSER_ARTIFACT" "--kernel=$KERNEL_FLAVOR" "$@"
    exit $?
fi
if [[ ${1:-} == --inside ]]; then
    # En el proceso elevado los argumentos inyectados van precedidos de --inside.
    shift
fi
PROFILE=development
RESUME=false
PROFILE_SELECTED=false
for arg in "$@"; do
    case "$arg" in
        --resume) RESUME=true ;;
        --minimal)
            if [[ "$PROFILE_SELECTED" == true ]]; then echo "Elige un solo perfil: --minimal, --iot o el perfil development predeterminado." >&2; exit 2; fi
            PROFILE=default; PROFILE_SELECTED=true ;;
        --iot)
            if [[ "$PROFILE_SELECTED" == true ]]; then echo "Elige un solo perfil: --minimal, --iot o el perfil development predeterminado." >&2; exit 2; fi
            PROFILE=iot; PROFILE_SELECTED=true ;;
        --jobs=*) BUILD_JOBS="${arg#*=}" ;;
        --version=*) VERSION="${arg#*=}" ;;
        --installer-dist=*) INSTALLER_DIST="${arg#*=}" ;;
        --browser-artifact=*) BROWSER_ARTIFACT="${arg#*=}" ;;
        --kernel=*) KERNEL_FLAVOR="${arg#*=}" ;;
        *) echo "Uso: $0 [--resume] [--minimal|--iot] [--jobs=N] [--browser-artifact=RUTA] [--kernel=zen|debian]" >&2; exit 2 ;;
    esac
done
if [[ ! "$BUILD_JOBS" =~ ^[1-9][0-9]*$ ]]; then
    echo "DYLANOS_BUILD_JOBS debe ser un entero positivo." >&2
    exit 2
fi
if (( BUILD_JOBS > CPU_COUNT )); then
    echo "Ajustando los trabajos de compilación a los $CPU_COUNT núcleos disponibles." >&2
    BUILD_JOBS="$CPU_COUNT"
fi
echo "Compilación paralela: $BUILD_JOBS trabajo(s). Ajusta con DYLANOS_BUILD_JOBS=N."
CHROOT="$WORK/chroot"
mkdir -p "$WORK"
for tool in debootstrap chroot mount python3; do
    command -v "$tool" >/dev/null || { echo "Falta herramienta: $tool" >&2; exit 1; }
done
if [[ -e "$CHROOT" && $RESUME != true ]]; then
    echo "Existe $CHROOT. Usa --resume para continuar; no se borrará automáticamente." >&2
    exit 1
fi
if [[ -e "$CHROOT" && $RESUME == true ]]; then
    # Never combine package sets from different profiles in a resumed chroot.
    # shellcheck source=scripts/lib/profile.sh
    . "$ROOT/scripts/lib/profile.sh"
    validate_dylanos_resume_profile "$CHROOT" "$PROFILE" "$WORK/profile" || exit 1
else
    # Guardar la selección antes de cualquier paso largo/interrumpible para
    # que --resume pueda validar que no se cambia de perfil.
    printf '%s\n' "$PROFILE" > "$WORK/profile"
fi
rm -f "$WORK/build-complete"
cleanup() {
    umount -R "$CHROOT/dev" 2>/dev/null || true
    umount "$CHROOT/proc" 2>/dev/null || true
    umount -R "$CHROOT/sys" 2>/dev/null || true
}
trap cleanup EXIT
if [[ ! -f "$CHROOT/etc/debian_version" ]]; then
    gpg --batch --yes --dearmor -o "$WORK/debian-trixie.gpg" "$ROOT/configs/keys/debian-trixie.asc"
    debootstrap --force-check-gpg --keyring="$WORK/debian-trixie.gpg" --variant=minbase --arch=amd64 trixie "$CHROOT" https://deb.debian.org/debian
fi
# Registrar el perfil antes de APT: una interrupción de instalación todavía
# debe poder reanudarse con el mismo perfil, nunca con otro.
printf '%s\n' "$PROFILE" > "$CHROOT/etc/dylanos-profile"
mount --rbind /dev "$CHROOT/dev"
mount --make-rslave "$CHROOT/dev"
mount -t proc proc "$CHROOT/proc"
mount --rbind /sys "$CHROOT/sys"
mount --make-rslave "$CHROOT/sys"
cp -L /etc/resolv.conf "$CHROOT/etc/resolv.conf"
# Los temporales del anfitrión pueden vivir fuera del chroot. Dentro del
# sistema en construcción, todas las herramientas deben usar su propio /tmp.
chroot() { TMPDIR=/tmp /usr/sbin/chroot "$@"; }
cat > "$CHROOT/etc/apt/sources.list" <<'EOF'
deb https://deb.debian.org/debian trixie main contrib non-free-firmware
deb https://deb.debian.org/debian trixie-updates main contrib non-free-firmware
deb https://security.debian.org/debian-security trixie-security main contrib non-free-firmware
EOF
mkdir -p "$CHROOT/tmp/dylanos-packages"
printf '#!/bin/sh\nexit 101\n' > "$CHROOT/usr/sbin/policy-rc.d"
chmod +x "$CHROOT/usr/sbin/policy-rc.d"
# shellcheck source=scripts/lib/packages.sh
. "$ROOT/scripts/lib/packages.sh"
groups=(default build)
case "$PROFILE" in
    development) groups+=(development) ;;
    iot) groups+=(iot) ;;
esac
rm -f "$CHROOT/tmp/dylanos-packages/"*.list "$CHROOT/tmp/dylanos-packages/"*.setup-repos.sh
for group in "${groups[@]}"; do
    parse_package_list "$ROOT/packages/$group/packages.list" > "$CHROOT/tmp/dylanos-packages/$group.list"
    if [[ -f "$ROOT/packages/$group/setup-repos.sh" ]]; then
        cp "$ROOT/packages/$group/setup-repos.sh" "$CHROOT/tmp/dylanos-packages/$group.setup-repos.sh"
    fi
done
chroot "$CHROOT" /usr/bin/env BUILD_JOBS="$BUILD_JOBS" PROFILE="$PROFILE" /bin/bash <<'CHROOT_SCRIPT'
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get -o Acquire::Retries=3 update
for setup in /tmp/dylanos-packages/*.setup-repos.sh; do
    if [[ -e "$setup" ]]; then bash "$setup"; fi
done
apt-get -o Acquire::Retries=3 update
# Resuelve los perfiles en una sola transacción APT para evitar repetir
# resolución de dependencias y configuración de dpkg por cada lista.
all_packages=/tmp/dylanos-packages/all-packages.txt
: > "$all_packages"
for list in /tmp/dylanos-packages/*.list; do
    [[ -f "$list" ]] && cat "$list" >> "$all_packages"
done
# Evita paquetes recomendados no solicitados; dependencias obligatorias siguen instalándose.
xargs -r -a "$all_packages" apt-get -o Acquire::Retries=3 install -y --no-install-recommends
# El broker MQTT queda instalado para uso IoT local/remoto, pero no se inicia
# automáticamente: el usuario decide cuándo exponer el servicio en la red.
if [[ "${PROFILE:-}" == iot ]]; then
    systemctl --root=/ disable mosquitto.service 2>/dev/null || true
fi
# La Store usa el backend Flatpak real de libdiscover. Flathub queda como
# remoto del sistema para todos los usuarios; --if-not-exists mantiene los
# builds --resume idempotentes y conserva cualquier configuración existente.
flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
sed -i 's/^# es_ES.UTF-8 UTF-8/es_ES.UTF-8 UTF-8/; s/^# en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
update-locale LANG=es_ES.UTF-8
systemctl enable sddm NetworkManager
printf '%s\n' "$PROFILE" > /etc/dylanos-profile
passwd -l root
CHROOT_SCRIPT
# shellcheck source=scripts/lib/linux-zen.sh
. "$ROOT/scripts/lib/linux-zen.sh"
KERNEL_FLAVOR="$(dylanos_kernel_flavor "$KERNEL_FLAVOR")"
if [[ "$KERNEL_FLAVOR" == zen ]]; then
    chroot "$CHROOT" /bin/bash -s -- "$BUILD_JOBS" "$LINUX_ZEN_TAG" "$LINUX_ZEN_COMMIT" "$LINUX_ZEN_RELEASE" \
        < "$ROOT/scripts/lib/build-linux-zen.sh"
    dylanos_select_zen_kernel "$CHROOT" >/dev/null
else
    dylanos_select_kernel "$CHROOT" debian >/dev/null
fi
mkdir -p "$CHROOT/tmp/dylanos-src"
# DylanOS Browser: el build candidato genera un payload con inventario SHA-256.
# Debhelper lo vuelve a verificar, construye el paquete dentro de Debian 13 y APT
# lo instala para que dependencias y base de dpkg queden reproducibles.
if [[ -n "$BROWSER_ARTIFACT" ]]; then
    rm -rf -- "$CHROOT/tmp/dylanos-src/dylanos-browser"
    rm -f -- "$CHROOT"/tmp/dylanos-src/dylanos-browser_*_amd64.deb
    mkdir -p "$CHROOT/tmp/dylanos-src/dylanos-browser/scripts/dylanos" \
        "$CHROOT/tmp/dylanos-src/dylanos-browser/artifacts/phase-2"
    cp -a "$ROOT/apps/dylanos-browser/debian" \
        "$CHROOT/tmp/dylanos-src/dylanos-browser/"
    cp -a "$ROOT/apps/dylanos-browser/scripts/dylanos/package_payload.py" \
        "$CHROOT/tmp/dylanos-src/dylanos-browser/scripts/dylanos/"
    cp -a "$BROWSER_ARTIFACT" \
        "$CHROOT/tmp/dylanos-src/dylanos-browser/artifacts/phase-2/package"
    chroot "$CHROOT" /bin/bash -c \
        'cd /tmp/dylanos-src/dylanos-browser && dpkg-buildpackage -b -us -uc'
    browser_debs=("$CHROOT"/tmp/dylanos-src/dylanos-browser_*_amd64.deb)
    if [[ ${#browser_debs[@]} -ne 1 || ! -f "${browser_debs[0]}" ]]; then
        echo "El empaquetado no produjo exactamente un dylanos-browser_*_amd64.deb." >&2
        exit 1
    fi
    chroot "$CHROOT" /usr/bin/env DEBIAN_FRONTEND=noninteractive apt-get -y --no-install-recommends install \
        "/tmp/dylanos-src/$(basename "${browser_debs[0]}")"
    browser_runtime="$CHROOT/usr/lib/dylanos-browser/dylanos-browser"
    browser_desktop="$CHROOT/usr/share/applications/org.dylanos.browser.desktop"
    [[ -x "$browser_runtime" && -f "$browser_desktop" ]] || {
        echo "El paquete DylanOS Browser no instaló el runtime o su lanzador canónico." >&2
        exit 1
    }
fi
if [[ -n "${INSTALLER_DIST:-}" ]]; then
    [[ -s "$INSTALLER_DIST/index.html" ]] || { echo "No existe el dist compilado del instalador: $INSTALLER_DIST" >&2; exit 1; }
    python3 "$ROOT/scripts/stage.py" --version "$VERSION" --installer-dist "$INSTALLER_DIST" "$CHROOT"
else
    python3 "$ROOT/scripts/stage.py" --version "$VERSION" "$CHROOT"
fi
for app in calculator dylanos-app-center; do
    mkdir -p "$CHROOT/tmp/dylanos-src/$app"
    cp -a "$ROOT/apps/$app/CMakeLists.txt" "$ROOT/apps/$app/src" "$ROOT/apps/$app/qml" "$CHROOT/tmp/dylanos-src/$app/"
    for extra in data icons dylanos-app-center.desktop; do
        if [[ -e "$ROOT/apps/$app/$extra" ]]; then cp -a "$ROOT/apps/$app/$extra" "$CHROOT/tmp/dylanos-src/$app/"; fi
    done
    chroot "$CHROOT" cmake -S "/tmp/dylanos-src/$app" -B "/tmp/dylanos-src/$app/build" -GNinja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
    chroot "$CHROOT" cmake --build "/tmp/dylanos-src/$app/build" --parallel "$BUILD_JOBS"
    chroot "$CHROOT" cmake --install "/tmp/dylanos-src/$app/build"
done
# Módulo QML compartido ThemeTokens: Explorer, Configuration y Process lo
# importan desde qrc, así que debe estar en la ruta QML de Qt antes de compilar
# y de ejecutar sus tests. stage.py lo reinstala en el mismo sitio.
install -d "$CHROOT/usr/lib/x86_64-linux-gnu/qt6/qml/ThemeTokens"
install -m 0644 "$ROOT"/scripts/theme-tokens/ThemeTokens/* "$CHROOT/usr/lib/x86_64-linux-gnu/qt6/qml/ThemeTokens/"
# DylanOS Explorer: gestor de archivos nativo (Qt6/QML).
mkdir -p "$CHROOT/tmp/dylanos-src/dylanos-explorer"
cp -a "$ROOT/apps/dylanos-explorer/." "$CHROOT/tmp/dylanos-src/dylanos-explorer/"
chroot "$CHROOT" cmake -S /tmp/dylanos-src/dylanos-explorer -B /tmp/dylanos-src/dylanos-explorer/build -GNinja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
chroot "$CHROOT" cmake --build /tmp/dylanos-src/dylanos-explorer/build --parallel "$BUILD_JOBS"
chroot "$CHROOT" ctest --test-dir /tmp/dylanos-src/dylanos-explorer/build --output-on-failure
chroot "$CHROOT" cmake --install /tmp/dylanos-src/dylanos-explorer/build
# DylanOS Configuration: única app de configuración (Qt6/QML sobre módulos KCM).
mkdir -p "$CHROOT/tmp/dylanos-src/dylanos-configuration"
cp -a "$ROOT/apps/dylanos-configuration/." "$CHROOT/tmp/dylanos-src/dylanos-configuration/"
# Materializar el logo compartido dentro del árbol temporal que se compila.
rm -f "$CHROOT/tmp/dylanos-src/dylanos-configuration/assets/logo.png"
cp -a "$ROOT/branding/logo.png" "$CHROOT/tmp/dylanos-src/dylanos-configuration/assets/logo.png"
chroot "$CHROOT" cmake -S /tmp/dylanos-src/dylanos-configuration -B /tmp/dylanos-src/dylanos-configuration/build -GNinja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
chroot "$CHROOT" cmake --build /tmp/dylanos-src/dylanos-configuration/build --parallel "$BUILD_JOBS"
chroot "$CHROOT" cmake --install /tmp/dylanos-src/dylanos-configuration/build
# DylanOS Session Reveal: puente QML y monitor de encendido/desbloqueo de pantalla.
mkdir -p "$CHROOT/tmp/dylanos-src/dylanos-session-reveal"
cp -a "$ROOT/apps/dylanos-session-reveal/." "$CHROOT/tmp/dylanos-src/dylanos-session-reveal/"
chroot "$CHROOT" cmake -S /tmp/dylanos-src/dylanos-session-reveal -B /tmp/dylanos-src/dylanos-session-reveal/build -GNinja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
chroot "$CHROOT" cmake --build /tmp/dylanos-src/dylanos-session-reveal/build --parallel "$BUILD_JOBS"
chroot "$CHROOT" env QT_QPA_PLATFORM=offscreen \
    ctest --test-dir /tmp/dylanos-src/dylanos-session-reveal/build --output-on-failure
chroot "$CHROOT" cmake --install /tmp/dylanos-src/dylanos-session-reveal/build
# DylanOS Store: fork nativo de Discover (libdiscover + UI del prototipo).
mkdir -p "$CHROOT/tmp/dylanos-src/dylanos-store" "$CHROOT/tmp/dylanos-src/catalog"
cp -a "$ROOT/apps/dylanos-store/src/." "$CHROOT/tmp/dylanos-src/dylanos-store/"
rm -f "$CHROOT/tmp/dylanos-src/dylanos-store/store/data/logo.png"
cp -a "$ROOT/branding/logo.png" "$CHROOT/tmp/dylanos-src/dylanos-store/store/data/logo.png"
cp -a "$ROOT/apps/dylanos-store/catalog/store.db" "$CHROOT/tmp/dylanos-src/catalog/"
chroot "$CHROOT" cmake -S /tmp/dylanos-src/dylanos-store -B /tmp/dylanos-src/dylanos-store/build -GNinja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
chroot "$CHROOT" cmake --build /tmp/dylanos-src/dylanos-store/build --parallel "$BUILD_JOBS"
chroot "$CHROOT" ctest --test-dir /tmp/dylanos-src/dylanos-store/build --output-on-failure
chroot "$CHROOT" cmake --install /tmp/dylanos-src/dylanos-store/build
# DylanOS Process: monitor de procesos nativo (núcleo Rust + Qt6/QML).
#
# El núcleo Rust se compila DENTRO del chroot para que el binario enlace la
# glibc y las bibliotecas Qt del ISO, no las del host de desarrollo. El crate no
# tiene dependencias externas, así que `--offline` funciona sin red. rustc y
# cargo se instalan solo para compilar y se purgan al final, como el resto de
# las herramientas de build.
mkdir -p "$CHROOT/tmp/dylanos-src/dylanos-process"
cp -a "$ROOT/apps/dylanos-process/." "$CHROOT/tmp/dylanos-src/dylanos-process/"
# El árbol de compilación de Rust del host no entra en el chroot (arquitectura
# y rutas distintas, y son ~100 MB): se compila desde cero allí.
rm -rf "$CHROOT/tmp/dylanos-src/dylanos-process/core/target"
chroot "$CHROOT" /bin/bash -c 'set -euo pipefail
    apt-get -y install --no-install-recommends rustc cargo
    cd /tmp/dylanos-src/dylanos-process/core
    cargo build --release --offline --locked
'
chroot "$CHROOT" cmake -S /tmp/dylanos-src/dylanos-process -B /tmp/dylanos-src/dylanos-process/build -GNinja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
# La interfaz QML son ~20 unidades de compilación grandes: con 4 jobs en un host
# de 8 GB g++ llega a morir con "internal compiler error: Segmentation fault"
# (OOM). Se limita este target a 2 jobs; el resto del build conserva BUILD_JOBS.
chroot "$CHROOT" cmake --build /tmp/dylanos-src/dylanos-process/build --parallel 2
# Los tests de la interfaz (QtQuickTest, offscreen) corren en el chroot: es el
# único sitio donde existe la misma pila Qt que verá el usuario.
chroot "$CHROOT" env QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    ctest --test-dir /tmp/dylanos-src/dylanos-process/build --output-on-failure
chroot "$CHROOT" cmake --install /tmp/dylanos-src/dylanos-process/build

# ── DylanOS Welcome ─────────────────────────────────────────────────────────
# Sustituye a KDE Plasma Welcome. React se ejecuta en el motor JS de Qt con un
# reconciliador propio (sin navegador); los datos reales vienen de un núcleo
# Rust sin dependencias. El paquete JS se genera aquí, con el usuario actual y
# fuera del chroot (Node no se instala en el ISO); el resto se compila dentro,
# contra la misma pila Qt/glibc que verá el usuario.
command -v npm >/dev/null || { echo "build.sh: falta npm para empaquetar DylanOS Welcome" >&2; exit 1; }
(cd "$ROOT/apps/dylanos-welcome/ui" && npm ci --no-audit --no-fund && npm run build)
rm -rf "$CHROOT/tmp/dylanos-src/dylanos-welcome" "$CHROOT/tmp/dylanos-src/welcome-packages"
mkdir -p "$CHROOT/tmp/dylanos-src/dylanos-welcome" "$CHROOT/tmp/dylanos-src/welcome-packages"
cp -a "$ROOT/apps/dylanos-welcome/." "$CHROOT/tmp/dylanos-src/dylanos-welcome/"
rm -rf "$CHROOT/tmp/dylanos-src/dylanos-welcome/core/target" "$CHROOT/tmp/dylanos-src/dylanos-welcome/ui/node_modules"
for profile in iot gaming development; do
    mkdir -p "$CHROOT/tmp/dylanos-src/welcome-packages/$profile"
    cp "$ROOT/packages/$profile/packages.list" "$CHROOT/tmp/dylanos-src/welcome-packages/$profile/"
done
chroot "$CHROOT" /bin/bash -c 'set -euo pipefail
    apt-get -y install --no-install-recommends rustc cargo
    cd /tmp/dylanos-src/dylanos-welcome/core
    cargo test --release --offline --locked
    cargo build --release --offline --locked
'
chroot "$CHROOT" cmake -S /tmp/dylanos-src/dylanos-welcome -B /tmp/dylanos-src/dylanos-welcome/build -GNinja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr \
    -DDYLANOS_PACKAGES_SRC=/tmp/dylanos-src/welcome-packages
chroot "$CHROOT" cmake --build /tmp/dylanos-src/dylanos-welcome/build --parallel "$BUILD_JOBS"
chroot "$CHROOT" env QT_QPA_PLATFORM=offscreen \
    ctest --test-dir /tmp/dylanos-src/dylanos-welcome/build --output-on-failure
chroot "$CHROOT" cmake --install /tmp/dylanos-src/dylanos-welcome/build

# ── Centro de Control ───────────────────────────────────────────────────────
# Emergente nativa del icono de la barra superior: React (QJSEngine) pintado con
# el SceneWidget de Welcome, núcleo Rust con datos reales (nmcli, bluetoothctl,
# pactl, PowerDevil, playerctl, plasmanotifyrc). LayerShellQt la ancla arriba a
# la derecha en Wayland y KF6WindowSystem pide el blur a KWin; sus -dev solo
# existen durante el build.
(cd "$ROOT/apps/dylanos-control-center-app/ui" && npm ci --no-audit --no-fund && npm run build)
rm -rf "$CHROOT/tmp/dylanos-src/dylanos-control-center-app"
mkdir -p "$CHROOT/tmp/dylanos-src/dylanos-control-center-app"
cp -a "$ROOT/apps/dylanos-control-center-app/." "$CHROOT/tmp/dylanos-src/dylanos-control-center-app/"
rm -rf "$CHROOT/tmp/dylanos-src/dylanos-control-center-app/core/target" \
       "$CHROOT/tmp/dylanos-src/dylanos-control-center-app/ui/node_modules" \
       "$CHROOT/tmp/dylanos-src/dylanos-control-center-app/prototipos"
chroot "$CHROOT" /bin/bash -c 'set -euo pipefail
    apt-get -y install --no-install-recommends liblayershellqtinterface-dev libkf6windowsystem-dev
    cd /tmp/dylanos-src/dylanos-control-center-app/core
    cargo test --release --offline --locked
'
chroot "$CHROOT" cmake -S /tmp/dylanos-src/dylanos-control-center-app -B /tmp/dylanos-src/dylanos-control-center-app/build -GNinja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr \
    -DDYLANOS_RENDERER_DIR=/tmp/dylanos-src/dylanos-welcome/shell
chroot "$CHROOT" cmake --build /tmp/dylanos-src/dylanos-control-center-app/build --parallel "$BUILD_JOBS"
chroot "$CHROOT" env QT_QPA_PLATFORM=offscreen \
    ctest --test-dir /tmp/dylanos-src/dylanos-control-center-app/build --output-on-failure
chroot "$CHROOT" cmake --install /tmp/dylanos-src/dylanos-control-center-app/build
install -m 0755 "$ROOT/scripts/lib/runtime-libs.sh" "$CHROOT/tmp/dylanos-src/runtime-libs.sh"
chroot "$CHROOT" /bin/bash <<'CHROOT_SCRIPT'
set -euo pipefail
plymouth-set-default-theme dylanos
update-initramfs -u -k all
# Herramienta de compilación de la caché: se instala solo durante el build.
apt-get -y install --no-install-recommends desktop-file-utils
update-desktop-database /usr/share/applications
apt-get -y purge desktop-file-utils
# Lo compilado con CMake no lo registra dpkg: sin esto, purgar los -dev deja
# huérfanas sus bibliotecas (libqcoro6core0t64, libflatpak0…) y el autoremove
# las borra, con lo que la Store no arranca en la ISO.
/tmp/dylanos-src/runtime-libs.sh keep
# rustc y cargo solo se necesitan para compilar el núcleo de DylanOS Process:
# no se envía una cadena de herramientas de Rust dentro del ISO. El autoremove
# posterior retira las dependencias que hayan traído.
apt-get -y purge rustc cargo
apt-get -y purge liblayershellqtinterface-dev libkf6windowsystem-dev
# Los -dev exclusivos de la DylanOS Store no se envían en el ISO.
apt-get -y purge libflatpak-dev libostree-dev libappstreamqt-dev libpackagekitqt6-dev \
    qcoro-qt6-dev kirigami-addons-dev libkirigami-dev libkf6xmlgui-dev \
    libkf6idletime-dev libkf6statusnotifieritem-dev libkf6notifications-dev \
    libkf6crash-dev libkf6dbusaddons-dev libkf6archive-dev qt6-svg-dev \
    libkf6iconthemes-dev libkf6auth-dev libksysguard-dev \
    libkf6globalaccel-dev libkf6itemmodels-dev libkf6newstuff-dev libkf6package-dev
# Un solo explorador de archivos (DylanOS Explorer) y una sola calculadora
# (dylanos-calculator): dolphin y kcalc entran como dependencias del
# metapaquete kde-plasma-desktop y se retiran del sistema final. El motor KIO
# del Explorer (libkf6kio*) y el resto de la pila Plasma permanecen intactos.
# DylanOS Console (Kitty) es la única terminal: konsole entra a veces como
# recomendación de kde-plasma-desktop y se retira del sistema final.
# Firefox ESR se conserva como navegador predeterminado.
apt-get -y purge dolphin dolphin-plugins kcalc konsole
# KDE Plasma Welcome (si lo trajo kde-plasma-desktop) se sustituye por DylanOS Welcome.
apt-get -y purge plasma-welcome
# Retira únicamente dependencias automáticas que APT confirme como huérfanas.
apt-get -y autoremove --purge
/tmp/dylanos-src/runtime-libs.sh verify
apt-get clean
# Store/libdiscover consulta AppStream para resolver componentes y mostrar apps.
# Materializar la caché antes de borrar los índices APT: quitarlos sin cachear
# deja la tienda vacía aunque el catálogo editorial tenga entradas.
appstreamcli refresh-cache --force
# Los índices APT descargados sí pueden retirarse: el caché AppStream ya quedó.
rm -rf /var/lib/apt/lists/*
rm -f /usr/sbin/policy-rc.d
rm -rf /tmp/dylanos-packages /tmp/dylanos-src
truncate -s 0 /etc/machine-id
rm -f /var/lib/dbus/machine-id
ln -s /etc/machine-id /var/lib/dbus/machine-id
CHROOT_SCRIPT
# shellcheck disable=SC2016
chroot "$CHROOT" dpkg-query -W -f='${Package} ${Version}\n' > "$WORK/packages.manifest"
printf '%s\n' "$PROFILE" > "$WORK/profile"
touch "$WORK/build-complete"
echo "Sistema construido: $CHROOT. Siguiente paso: bash scripts/iso.sh"
