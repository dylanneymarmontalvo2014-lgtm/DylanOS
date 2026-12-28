#!/usr/bin/env bash
# shellcheck disable=SC2034 # Variables consumidas por build.sh e iso.sh.
# Versión fijada al lanzamiento oficial; actualizar tag, commit y release juntos.
LINUX_ZEN_TAG=v7.3.10-zen1
LINUX_ZEN_COMMIT=6cd4d87cde2140f3a971b3968f5c43559e952718
LINUX_ZEN_RELEASE=7.3.10-zen1

dylanos_select_zen_kernel() {
    local root="$1"
    local release="$LINUX_ZEN_RELEASE"
    if [[ ! -s "$root/boot/vmlinuz-$release" ||
          ! -s "$root/boot/initrd.img-$release" ||
          ! -d "$root/lib/modules/$release" ]]; then
        echo "Falta el kernel Linux Zen $release completo. Ejecuta scripts/build.sh --resume." >&2
        return 1
    fi
    printf 'vmlinuz-%s\n' "$release"
}

# DYLANOS_KERNEL=debian construye la ISO con el kernel Debian del chroot y
# omite la compilación de Linux Zen; zen sigue siendo el valor predeterminado.
dylanos_kernel_flavor() {
    local flavor="${1:-zen}"
    case "$flavor" in
        zen|debian) printf '%s\n' "$flavor" ;;
        *) echo "DYLANOS_KERNEL debe ser zen o debian (recibido: $flavor)." >&2; return 2 ;;
    esac
}

dylanos_select_kernel() {
    local root="$1"
    local flavor
    flavor="$(dylanos_kernel_flavor "${2:-zen}")" || return 2
    if [[ "$flavor" == zen ]]; then
        dylanos_select_zen_kernel "$root"
        return
    fi
    local vmlinuz release
    vmlinuz="$(find "$root/boot" -maxdepth 1 -type f -name 'vmlinuz-*-amd64' -printf '%f\n' 2>/dev/null | sort -V | tail -1)"
    release="${vmlinuz#vmlinuz-}"
    if [[ -z "$vmlinuz" || ! -s "$root/boot/$vmlinuz" ||
          ! -s "$root/boot/initrd.img-$release" || ! -d "$root/lib/modules/$release" ]]; then
        echo "Falta el kernel Debian completo en $root/boot. Ejecuta scripts/build.sh --resume." >&2
        return 1
    fi
    printf '%s\n' "$vmlinuz"
}
