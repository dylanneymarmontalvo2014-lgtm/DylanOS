 #!/usr/bin/env bash
# Tests del mecanismo de paquetes de DylanOS.
# Cubre: scripts/lib/packages.sh (parser de listas) y las listas reales en packages/.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LIB="$ROOT/scripts/lib/packages.sh"

PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }

fail() {
    echo "FAIL: $1"
    FAIL=$((FAIL + 1))
}

# assert_eq <descripción> <esperado> <obtenido>
assert_eq() {
    local desc="$1" expected="$2" actual="$3"
    if [ "$expected" = "$actual" ]; then
        pass
    else
        fail "$desc — esperado [$expected], obtenido [$actual]"
    fi
}

# assert_contains_line <descripción> <texto multilinea> <línea esperada>
assert_contains_line() {
    local desc="$1" haystack="$2" needle="$3"
    if printf '%s\n' "$haystack" | grep -qx -- "$needle"; then
        pass
    else
        fail "$desc — [$needle] no encontrado"
    fi
}

# assert_command_fails <descripción> <comando...>
assert_command_fails() {
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        fail "$desc — se esperaba fallo, terminó OK"
    else
        pass
    fi
}

if [ ! -f "$LIB" ]; then
    echo "FATAL: no existe $LIB"
    exit 1
fi
# shellcheck source=scripts/lib/packages.sh
. "$LIB"

FIX="$(mktemp -d)"
trap 'rm -rf "$FIX"' EXIT

# ------------------------------------------------------------------
# parse_package_list
# ------------------------------------------------------------------

# Ignora comentarios y líneas vacías
printf '%s\n' '# sistema base' '' 'git' > "$FIX/comentarios.list"
out="$(parse_package_list "$FIX/comentarios.list")"
assert_eq "ignora comentarios y líneas vacías" "git" "$out"

# Recorta espacios y tabuladores alrededor del nombre
printf '%s\n' '   codium	' > "$FIX/espacios.list"
out="$(parse_package_list "$FIX/espacios.list")"
assert_eq "recorta espacios alrededor del nombre" "codium" "$out"

# Elimina retornos de carro (listas con finales CRLF)
printf 'git\r\ncodium\r\n' > "$FIX/crlf.list"
out="$(parse_package_list "$FIX/crlf.list")"
assert_eq "elimina retornos de carro (CRLF)" "git
codium" "$out"

# Recorta comentarios al final de línea
printf '%s\n' 'build-essential # toolchain básico' > "$FIX/inline.list"
out="$(parse_package_list "$FIX/inline.list")"
assert_eq "recorta comentarios en línea" "build-essential" "$out"

# Conserva el orden del archivo
printf '%s\n' 'b' 'a' > "$FIX/orden.list"
out="$(parse_package_list "$FIX/orden.list")"
assert_eq "conserva el orden del archivo" "b
a" "$out"

# Falla si la lista no existe (fail fast)
assert_command_fails "falla si la lista no existe" \
    parse_package_list "$FIX/no-existe.list"

# ------------------------------------------------------------------
# Listas reales del repositorio
# ------------------------------------------------------------------

DEFAULT_LIST="$ROOT/packages/default/packages.list"
DEV_LIST="$ROOT/packages/development/packages.list"
IOT_LIST="$ROOT/packages/iot/packages.list"

assert_eq "la lista default existe" "si" "$([ -f "$DEFAULT_LIST" ] && echo si || echo no)"
assert_eq "la lista development existe" "si" "$([ -f "$DEV_LIST" ] && echo si || echo no)"
assert_eq "la lista IoT existe" "si" "$([ -f "$IOT_LIST" ] && echo si || echo no)"

default_pkgs="$(parse_package_list "$DEFAULT_LIST" 2>/dev/null || true)"
dev_pkgs="$(parse_package_list "$DEV_LIST" 2>/dev/null || true)"
iot_pkgs="$(parse_package_list "$IOT_LIST" 2>/dev/null || true)"

# Paquetes del sistema base migrados del build.sh original
for p in linux-image-amd64 systemd-sysv kde-plasma-desktop sddm parted \
    squashfs-tools neowofetch sudo network-manager kitty imagemagick playerctl \
    power-profiles-daemon papirus-icon-theme fonts-symbola; do
    assert_contains_line "default contiene $p" "$default_pkgs" "$p"
done
# DylanOS Explorer no es un paquete apt: se compila desde apps/dylanos-explorer.
assert_eq "explorer se compila en build" "si" "$(grep -q 'dylanos-src/dylanos-explorer' "$ROOT/scripts/build.sh" && echo si || echo no)"
assert_contains_line "Explorer tiene el módulo QML QtQuick.Shapes en runtime" \
    "$default_pkgs" "qml6-module-qtquick-shapes"
assert_contains_line "El shell tiene Plasma5Support en runtime" \
    "$default_pkgs" "qml6-module-org-kde-plasma-plasma5support"
# DylanOS Widgets: Fotos necesita FolderListModel y el Portapapeles lee con xclip
# en la sesión X11 del ISO. Sin ellos esos dos widgets mostrarían su estado
# explícito de «falta backend» en lugar de funcionar.
assert_contains_line "Widgets Fotos tiene FolderListModel en runtime" \
    "$default_pkgs" "qml6-module-qt-labs-folderlistmodel"
assert_contains_line "Widgets Portapapeles tiene xclip en runtime" \
    "$default_pkgs" "xclip"
assert_contains_line "Neofetch conserva ImageMagick para el logo de Kitty" \
    "$default_pkgs" "imagemagick"
assert_eq "default ya no contiene dolphin" "no" \
    "$(printf '%s' "$default_pkgs" | grep -qx dolphin && echo si || echo no)"
assert_eq "default ya no contiene konsole" "no" \
    "$(printf '%s' "$default_pkgs" | grep -qx konsole && echo si || echo no)"
assert_eq "default ya no contiene fastfetch" "no" \
    "$(printf '%s' "$default_pkgs" | grep -qx fastfetch && echo si || echo no)"
assert_eq "default no pide el paquete obsoleto neofetch" "no" \
    "$(printf '%s' "$default_pkgs" | grep -qx neofetch && echo si || echo no)"
assert_eq "default instala Firefox ESR" "si" \
    "$(printf '%s' "$default_pkgs" | grep -qx firefox-esr && echo si || echo no)"
assert_eq "el build conserva Firefox ESR" "no" \
    "$(grep -q 'purge dolphin dolphin-plugins kcalc konsole firefox-esr' "$ROOT/scripts/build.sh" && echo si || echo no)"
assert_eq "el build purga konsole" "si" \
    "$(grep -q 'purge dolphin dolphin-plugins kcalc konsole' "$ROOT/scripts/build.sh" && echo si || echo no)"
assert_contains_line "build contiene Debhelper para empaquetar Browser" \
    "$(parse_package_list "$ROOT/packages/build/packages.list")" "debhelper"
assert_eq "DylanOS Browser se empaqueta e instala en el chroot" "si" \
    "$(grep -q 'dpkg-buildpackage' "$ROOT/scripts/build.sh" && grep -q 'dylanos-browser_\*_amd64.deb' "$ROOT/scripts/build.sh" && echo si || echo no)"
assert_eq "el empaquetado del Browser depende del candidato" "si" \
    "$(grep -q 'if \[\[ -n "\$BROWSER_ARTIFACT" \]\]; then' "$ROOT/scripts/build.sh" && echo si || echo no)"
assert_eq "APT instala el paquete Browser sin frontend interactivo" "si" \
    "$(grep -A2 'chroot.*apt-get.*install' "$ROOT/scripts/build.sh" | grep -q 'DEBIAN_FRONTEND=noninteractive' && echo si || echo no)"
assert_eq "default no instala el monitor upstream duplicado" "no" \
    "$(printf '%s' "$default_pkgs" | grep -qx plasma-systemmonitor && echo si || echo no)"
# La sesión del ISO es X11: sin kwin-x11 no hay gestor de ventanas (ni
# decoraciones, ni compositor, ni atajos de KWin) porque el build instala con
# --no-install-recommends y kde-plasma-desktop solo recomienda kwin-x11.
assert_contains_line "default instala kwin-x11 para la sesión X11" "$default_pkgs" "kwin-x11"
# DylanOS Process es ahora un monitor propio (núcleo Rust + Qt6/QML). Los
# checks apuntan a su estructura real: núcleo, interfaz y pruebas de interfaz.
assert_eq "DylanOS Process compila el núcleo Rust en el build" "si" \
    "$(grep -q 'cargo build --release --offline --locked' "$ROOT/scripts/build.sh" && echo si || echo no)"
assert_eq "DylanOS Process tiene desktop ID independiente" "si" \
    "$(grep -q 'org.dylanos.process.desktop' "$ROOT/scripts/stage.py" && echo si || echo no)"
assert_eq "DylanOS Process no sobrescribe el binario de KDE" "si" \
    "$(grep -q 'qt_add_executable(dylanos-process' "$ROOT/apps/dylanos-process/CMakeLists.txt" && echo si || echo no)"
assert_eq "DylanOS Process instala su propio ejecutable" "si" \
    "$(grep -q 'install(TARGETS dylanos-process' "$ROOT/apps/dylanos-process/CMakeLists.txt" && echo si || echo no)"
assert_eq "DylanOS Process exige confirmación antes de terminar" "si" \
    "$(grep -q 'confirming = true' "$ROOT/apps/dylanos-process/qml/ProcessesPage.qml" && grep -q 'forceTerminateProcess' "$ROOT/apps/dylanos-process/qml/ProcessesPage.qml" && echo si || echo no)"
assert_eq "DylanOS Process corre sus tests de interfaz en el build" "si" \
    "$(grep -q 'ctest --test-dir /tmp/dylanos-src/dylanos-process/build' "$ROOT/scripts/build.sh" && echo si || echo no)"
assert_eq "el build purga la cadena de herramientas de Rust" "si" \
    "$(grep -q 'apt-get -y purge rustc cargo' "$ROOT/scripts/build.sh" && echo si || echo no)"

# Calamares quedó eliminado: el instalador propio debe ocupar su lugar.
assert_eq "default ya no contiene calamares" "no" \
    "$(printf '%s' "$default_pkgs" | grep -qx calamares && echo si || echo no)"
# El build reduce bloat sin desinstalar paquetes explícitos del proyecto.
build_script="$ROOT/scripts/build.sh"
assert_eq "APT omite recommends no solicitados" "si" \
    "$(grep -q -- '--no-install-recommends' "$build_script" && echo si || echo no)"
assert_eq "APT elimina solo dependencias huérfanas después de las purgas" "si" \
    "$(grep -q 'apt-get -y autoremove --purge' "$build_script" && echo si || echo no)"
assert_eq "APT limpia los índices descargados tras purgar paquetes" "si" \
    "$(grep -q 'rm -rf /var/lib/apt/lists/\*' "$build_script" && \
      [ "$(grep -n 'apt-get -y autoremove --purge' "$build_script" | cut -d: -f1)" -lt "$(grep -n 'rm -rf /var/lib/apt/lists/\*' "$build_script" | cut -d: -f1)" ] && echo si || echo no)"
# Lo compilado con CMake no lo registra dpkg: sus bibliotecas (libqcoro6core0t64,
# libflatpak0…) se marcan manuales antes de purgar los -dev y se verifican después.
keep_line="$(grep -n 'runtime-libs.sh keep' "$build_script" | cut -d: -f1)"
first_dev_purge_line="$(grep -n 'apt-get -y purge .*-dev' "$build_script" | head -1 | cut -d: -f1)"
autoremove_line="$(grep -n 'apt-get -y autoremove --purge' "$build_script" | cut -d: -f1)"
verify_line="$(grep -n 'runtime-libs.sh verify' "$build_script" | cut -d: -f1)"
assert_eq "el build copia runtime-libs.sh al chroot" "si" \
    "$(grep -q 'scripts/lib/runtime-libs.sh" "$CHROOT/tmp/dylanos-src/runtime-libs.sh"' "$build_script" && echo si || echo no)"
assert_eq "las bibliotecas de ejecución se protegen antes de purgar los -dev" "si" \
    "$([ -n "$keep_line" ] && [ -n "$first_dev_purge_line" ] && [ "$keep_line" -lt "$first_dev_purge_line" ] && echo si || echo no)"
assert_eq "el build falla si a un binario propio le falta una biblioteca" "si" \
    "$([ -n "$verify_line" ] && [ -n "$autoremove_line" ] && [ "$verify_line" -gt "$autoremove_line" ] && echo si || echo no)"
assert_eq "runtime-libs.sh no usa sustitución de procesos (el chroot puede no tener /dev/fd)" "no" \
    "$(grep -q '< <(' "$ROOT/scripts/lib/runtime-libs.sh" && echo si || echo no)"
appstream_cache_line="$(grep -n 'appstreamcli refresh-cache --force' "$build_script" | cut -d: -f1)"
apt_lists_cleanup_line="$(grep -n 'rm -rf /var/lib/apt/lists/\*' "$build_script" | cut -d: -f1)"
assert_eq "AppStream crea su caché antes de borrar índices APT" "si" \
    "$([ -n "$appstream_cache_line" ] && [ -n "$apt_lists_cleanup_line" ] && [ "$appstream_cache_line" -lt "$apt_lists_cleanup_line" ] && echo si || echo no)"
assert_eq "desktop-file-utils es temporal para generar la caché de escritorio" "si" \
    "$(grep -q 'apt-get -y install --no-install-recommends desktop-file-utils' "$build_script" && grep -q 'apt-get -y purge desktop-file-utils' "$build_script" && echo si || echo no)"

assert_eq "los perfiles se instalan en una sola transacción APT" "si" \
    "$(grep -q 'all_packages=/tmp/dylanos-packages/all-packages.txt' "$build_script" && \
      grep -q 'xargs -r -a "$all_packages" apt-get' "$build_script" && \
      ! grep -q 'xargs -r -a "$list" apt-get' "$build_script" && echo si || echo no)"
assert_eq "CMake usa trabajos configurables" "si" \
    "$(grep -q -- '--parallel "$BUILD_JOBS"' "$build_script" && echo si || echo no)"
assert_eq "el límite predeterminado de trabajos es cuatro" "si" \
    "$(grep -q 'DEFAULT_BUILD_JOBS > 4' "$build_script" && echo si || echo no)"
assert_eq "los trabajos se limitan a los núcleos disponibles" "si" \
    "$(grep -q 'BUILD_JOBS > CPU_COUNT' "$build_script" && echo si || echo no)"

assert_eq "SquashFS usa procesadores configurables" "si" \
    "$(grep -q -- '-processors "\$SQUASHFS_PROCESSORS"' "$ROOT/scripts/iso.sh" && echo si || echo no)"
assert_eq "SquashFS limita procesadores a núcleos disponibles" "si" \
    "$(grep -q 'SQUASHFS_PROCESSORS > CPU_COUNT' "$ROOT/scripts/iso.sh" && echo si || echo no)"

# Apps declaradas en configs/default-apps.conf deben instalarse por defecto
conf_apps="$(grep -vE '^\[|^$|^[[:space:]]*[#;]' "$ROOT/configs/default-apps.conf")"
while IFS= read -r app; do
    [ -n "$app" ] || continue
    # In-tree applications are compiled by build.sh, not downloaded by APT.
    if [ "$app" = dylanos-calculator ]; then
        assert_eq "calculadora se compila en build" "si" "$(grep -q 'for app in calculator dylanos-app-center' "$ROOT/scripts/build.sh" && echo si || echo no)"
        continue
    fi
    if [ "$app" = dylanos-explorer ]; then
        assert_eq "explorer se compila en build" "si" "$(grep -q 'dylanos-src/dylanos-explorer' "$ROOT/scripts/build.sh" && echo si || echo no)"
        continue
    fi
    if [ "$app" = dylanos-browser ]; then
        assert_eq "browser se empaqueta en build" "si" "$(grep -q 'dpkg-buildpackage' "$ROOT/scripts/build.sh" && echo si || echo no)"
        continue
    fi
    if [ "$app" = firefox-esr ]; then
        assert_eq "Firefox ESR está en la lista default" "si" \
            "$(printf '%s' "$default_pkgs" | grep -qx firefox-esr && echo si || echo no)"
        continue
    fi
    assert_contains_line "default-apps.conf: $app está en la lista default" \
        "$default_pkgs" "$app"
done <<< "$conf_apps"

# Perfil IoT: mínimo 15 herramientas reales y selección separada del perfil general.
iot_count="$(printf '%s\n' "$iot_pkgs" | grep -c .)"
if [ "$iot_count" -ge 15 ]; then pass; else fail "iot debe incluir al menos 15 paquetes (actual: $iot_count)"; fi
for p in arduino gcc-avr avr-libc avrdude openocd esptool stm32flash mosquitto-clients \
    mosquitto python3-paho-mqtt python3-serial python3-can can-utils i2c-tools \
    gpiod python3-smbus sigrok-cli pulseview; do
    assert_contains_line "iot contiene $p" "$iot_pkgs" "$p"
done
assert_eq "build acepta --iot" "si" "$(grep -q -- '--iot' "$ROOT/scripts/build.sh" && echo si || echo no)"
assert_eq "iot se instala como perfil independiente" "si" "$(grep -q 'iot) groups+=(iot)' "$ROOT/scripts/build.sh" && echo si || echo no)"
assert_eq "development no se mezcla en perfil iot" "si" "$(grep -q 'development) groups+=(development)' "$ROOT/scripts/build.sh" && grep -q 'iot) groups+=(iot)' "$ROOT/scripts/build.sh" && echo si || echo no)"
assert_eq "mosquitto no queda habilitado automáticamente" "si" "$(grep -q 'systemctl --root=/ disable mosquitto.service' "$ROOT/scripts/build.sh" && echo si || echo no)"
assert_eq "el perfil de build queda registrado en la imagen" "si" "$(grep -q 'etc/dylanos-profile' "$ROOT/scripts/build.sh" && echo si || echo no)"

# Herramientas de desarrollo comprometidas en el diseño
for p in git build-essential curl wget openssh-client python3 python3-pip \
    nodejs npm code; do
    assert_contains_line "development contiene $p" "$dev_pkgs" "$p"
done

# ------------------------------------------------------------------
echo
echo "Pasaron: $PASS  Fallaron: $FAIL"
[ "$FAIL" -eq 0 ]
