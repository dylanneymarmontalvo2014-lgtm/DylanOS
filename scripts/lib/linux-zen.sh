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
