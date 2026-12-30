#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CHROOT="${1:-$ROOT/work/chroot}"

if [[ ! -x "$CHROOT/usr/bin/plasmawindowed" ]]; then
    echo "Falta plasmawindowed en el chroot: $CHROOT" >&2
    exit 1
fi

if (( EUID == 0 )); then
    sandbox="unshare"
elif sudo -n true 2>/dev/null; then
    sandbox="sudo"
elif command -v bwrap >/dev/null 2>&1; then
    sandbox="bwrap"
else
    echo "Se requiere sudo sin contraseña o bubblewrap para aislar plasmawindowed" >&2
    exit 1
fi

check_applet() {
    local applet="$1"
    local source="$ROOT/apps/$applet"
    if [[ "$applet" == com.dylanos.controlcenter ]]; then
        source="$ROOT/apps/dylanos-control-center"
    fi
    local output
    local status

    output="$(mktemp "${TMPDIR:-/tmp}/dylanos-${applet//./-}.XXXXXX.log")"
    mkdir -p "$CHROOT/usr/share/plasma/plasmoids/$applet"
    set +e
    if [[ "$sandbox" == "bwrap" ]]; then
        timeout 6 bwrap --unshare-all --share-net --die-with-parent \
            --ro-bind "$CHROOT" / --dev /dev --proc /proc --tmpfs /tmp \
            --bind "$source" "/usr/share/plasma/plasmoids/$applet" \
            --setenv QT_QPA_PLATFORM offscreen \
            /usr/bin/dbus-run-session -- /usr/bin/plasmawindowed "$applet" \
            >"$output" 2>&1
    else
        local -a elevate=()
        if [[ "$sandbox" == "sudo" ]]; then
            elevate=(sudo -n)
        fi
        # Los parámetros posicionales se expanden en el bash aislado.
        # shellcheck disable=SC2016
        "${elevate[@]}" unshare --mount --propagation private bash -c '
            set -euo pipefail
            mount --rbind /dev "$1/dev"
            mount --make-rslave "$1/dev"
            mount -t proc proc "$1/proc"
            mount --bind "$2" "$1/usr/share/plasma/plasmoids/$3"
            QT_QPA_PLATFORM=offscreen timeout 6 chroot "$1" \
                /usr/bin/dbus-run-session -- /usr/bin/plasmawindowed "$3"
        ' audit "$CHROOT" "$source" "$applet" >"$output" 2>&1
    fi
    status=$?
    set -e

    if [[ $status -ne 0 && $status -ne 124 ]]; then
        cat "$output" >&2
        rm -f -- "$output"
        echo "$applet terminó con estado $status" >&2
        return 1
    fi

    if grep -E 'error when loading applet|QQmlComponent: Component is not ready|ReferenceError:|TypeError:|not a type|Unable to assign' "$output"; then
        rm -f -- "$output"
        echo "$applet produjo errores QML" >&2
        return 1
    fi

    rm -f -- "$output"
    echo "OK: $applet carga sin errores QML"
}

check_applet com.dylanos.activeapp
check_applet com.dylanos.topclock
check_applet com.dylanos.dock

check_applet com.dylanos.controlcenter
