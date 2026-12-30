#!/usr/bin/env bash
# Ejecutar exclusivamente DENTRO del chroot Debian del builder.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
jobs="$1"
tag="$2"
commit="$3"
release="$4"
[[ "$jobs" =~ ^[1-9][0-9]*$ && "$commit" =~ ^[0-9a-f]{40}$ &&
   "$tag" == "v$release" && "$release" =~ ^[0-9]+\.[0-9]+\.[0-9]+-zen[0-9]+$ ]] || exit 2
[[ -f /etc/dylanos-profile && -f /etc/debian_version ]] || {
    echo 'Linux Zen debe compilarse en el chroot de DylanOS.' >&2; exit 1;
}
image="linux-image-$release"
if [[ "$(dpkg-query -W -f='${db:Status-Status}' "$image" 2>/dev/null || true)" == installed &&
      -s "/boot/vmlinuz-$release" && -d "/lib/modules/$release" ]]; then
    [[ -s "/boot/initrd.img-$release" ]] || update-initramfs -c -k "$release"
    exit 0
fi
# Mantener el kernel Debian como base de configuración y vía de recuperación;
# el kernel oficial Zen será el que arranque la ISO.
base_config="$(find /boot -maxdepth 1 -type f -name 'config-*-amd64' -print | sort -V | tail -1)"
[[ -s "$base_config" ]] || { echo 'Falta la configuración Debian amd64.' >&2; exit 1; }

deps=(git bc bison flex libssl-dev libelf-dev libdw-dev cpio kmod rsync fakeroot dpkg-dev zstd openssl)
new_deps=()
for pkg in "${deps[@]}"; do
    if [[ "$(dpkg-query -W -f='${db:Status-Status}' "$pkg" 2>/dev/null || true)" != installed ]]; then
        new_deps+=("$pkg")
    fi
done
# No cambiar las marcas manual/automática de dependencias ya instaladas.
# El cleanup general de build.sh retirará las nuevas que queden huérfanas.
if (( ${#new_deps[@]} )); then
    apt-get -o Acquire::Retries=3 install -y --no-install-recommends "${new_deps[@]}"
    apt-mark auto "${new_deps[@]}"
fi
tmp="$(mktemp -d /tmp/dylanos-linux-zen.XXXXXX)"
trap 'rm -rf -- "$tmp"' EXIT
git -c advice.detachedHead=false clone --depth=1 --single-branch --branch "$tag" \
    https://github.com/zen-kernel/zen-kernel.git "$tmp/source"
cd "$tmp/source"
[[ "$(git rev-parse HEAD)" == "$commit" ]] || {
    echo 'El commit de Linux Zen no coincide con el oficial fijado.' >&2; exit 1;
}
cp "$base_config" .config
# No reutilizar certificados privados, rutas internas de Debian o sufijos ABI.
# Las mitigaciones de seguridad y los controladores de Debian se conservan.
scripts/config --set-str LOCALVERSION '' --disable LOCALVERSION_AUTO \
    --set-str SYSTEM_TRUSTED_KEYS '' --set-str SYSTEM_REVOCATION_KEYS '' \
    --set-str MODULE_SIG_KEY certs/signing_key.pem \
    --disable DEBUG_INFO_DWARF_TOOLCHAIN_DEFAULT --disable DEBUG_INFO_DWARF4 \
    --disable DEBUG_INFO_DWARF5 --enable DEBUG_INFO_NONE
make LOCALVERSION= olddefconfig
[[ "$(make -s LOCALVERSION= kernelrelease)" == "$release" ]] || {
    echo 'La versión del kernel compilado no coincide con el lanzamiento fijado.' >&2; exit 1;
}
make -j "$jobs" LOCALVERSION= bindeb-pkg
# No reemplazar linux-libc-dev ni otros componentes Debian por paquetes upstream.
image_deb=''
for deb in "$tmp"/*.deb; do
    [[ -f "$deb" ]] || continue
    if [[ "$(dpkg-deb -f "$deb" Package)" == "$image" &&
          "$(dpkg-deb -f "$deb" Architecture)" == amd64 ]]; then
        [[ -z "$image_deb" ]] || { echo 'Hay más de una imagen Zen candidata.' >&2; exit 1; }
        image_deb="$deb"
    fi
done
[[ -n "$image_deb" ]] || { echo 'No se generó el .deb de Linux Zen.' >&2; exit 1; }
apt-get -y --no-install-recommends install "$image_deb"
[[ -s "/boot/initrd.img-$release" ]] || update-initramfs -c -k "$release"
[[ -s "/boot/vmlinuz-$release" && -s "/boot/initrd.img-$release" &&
   -d "/lib/modules/$release" ]]
