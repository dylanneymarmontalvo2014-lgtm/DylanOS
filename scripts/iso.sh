#!/usr/bin/env bash
set -euo pipefail
VERSION="${1:-${DYLANOS_VERSION:-1.1.0-pre-beta}}"
if [[ ! "$VERSION" =~ ^([0-9]+\.[0-9]+\.[0-9]+([+-][A-Za-z0-9.-]+)?|1\.0-beta)$ ]]; then
    echo "Versión DylanOS inválida: $VERSION" >&2
    exit 2
fi
if [[ $EUID -ne 0 ]]; then exec sudo env DYLANOS_VERSION="$VERSION" DYLANOS_KERNEL="${DYLANOS_KERNEL:-zen}" DYLANOS_INSTALLER_DIST="${DYLANOS_INSTALLER_DIST:-}" TMPDIR="${TMPDIR:-/tmp}" bash "$0" "$VERSION"; fi
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib/lock.sh
. "$ROOT/scripts/lib/lock.sh"
CPU_COUNT="$(nproc 2>/dev/null || printf '2')"
DEFAULT_SQUASHFS_PROCESSORS="$CPU_COUNT"
if (( DEFAULT_SQUASHFS_PROCESSORS > 4 )); then DEFAULT_SQUASHFS_PROCESSORS=4; fi
SQUASHFS_PROCESSORS="${DYLANOS_SQUASHFS_PROCESSORS:-$DEFAULT_SQUASHFS_PROCESSORS}"
if [[ ! "$SQUASHFS_PROCESSORS" =~ ^[1-9][0-9]*$ ]]; then
    echo "DYLANOS_SQUASHFS_PROCESSORS debe ser un entero positivo." >&2
    exit 2
fi
if (( SQUASHFS_PROCESSORS > CPU_COUNT )); then
    echo "Ajustando SquashFS a los $CPU_COUNT núcleos disponibles." >&2
    SQUASHFS_PROCESSORS="$CPU_COUNT"
fi
echo "SquashFS: $SQUASHFS_PROCESSORS procesador(es). Ajusta con DYLANOS_SQUASHFS_PROCESSORS=N."
WORK="$ROOT/work"
CHROOT="$WORK/chroot"
IMAGE="$WORK/iso"
VERSION="${DYLANOS_VERSION:-1.1.0-pre-beta}"
OUTPUT="$ROOT/DylanOS-${VERSION}-amd64.iso"
[[ -f "$WORK/build-complete" ]] || { echo 'Primero completa scripts/build.sh' >&2; exit 1; }
dylanos_acquire_build_lock "$ROOT" 'La construcción del sistema todavía está en marcha.'
for tool in mksquashfs grub-mkrescue xorriso; do
    command -v "$tool" >/dev/null || { echo "Falta herramienta: $tool" >&2; exit 1; }
done
if findmnt -rn -o TARGET | grep -q "^$CHROOT/"; then
    echo 'El chroot tiene montajes activos. Desmóntalos antes de generar la ISO.' >&2
    exit 1
fi
# shellcheck source=scripts/lib/linux-zen.sh
. "$ROOT/scripts/lib/linux-zen.sh"
KERNEL_FLAVOR="$(dylanos_kernel_flavor "${DYLANOS_KERNEL:-zen}")"
# Validar antes de gastar tiempo generando SquashFS.
dylanos_select_kernel "$CHROOT" "$KERNEL_FLAVOR" >/dev/null
# El payload DylanOS del chroot debe reflejar el repositorio ACTUAL. Los
# rebuilds manuales (p. ej. recompilar una sola app) dejan el staging
# desactualizado y el ISO hereda entradas .desktop y pines del dock viejos;
# stage.py es idempotente, así que re-ejecutarlo aquí lo garantiza.
if [[ -n "${DYLANOS_INSTALLER_DIST:-}" ]]; then
    python3 "$ROOT/scripts/stage.py" --version "$VERSION" --installer-dist "$DYLANOS_INSTALLER_DIST" "$CHROOT"
else
    python3 "$ROOT/scripts/stage.py" --version "$VERSION" "$CHROOT"
fi
mkdir -p "$IMAGE/live" "$IMAGE/boot/grub"
# Keep /boot in the filesystem: the installed system needs its own kernel.
# Excluir solo el CONTENIDO de los dirs virtuales: el root fusionado necesita
# /dev /proc /sys /run /tmp como puntos de montaje o /init muere en panic
# (ver docs/auditoria-boot-hang-initramfs.md).
sudo mksquashfs "$CHROOT" "$IMAGE/live/filesystem.squashfs.new" -noappend -comp zstd -Xcompression-level 15 -processors "$SQUASHFS_PROCESSORS" -wildcards -e 'dev/*' 'proc/*' 'sys/*' 'run/*' 'tmp/*'
sudo mv "$IMAGE/live/filesystem.squashfs.new" "$IMAGE/live/filesystem.squashfs"
# La ISO nunca elige el kernel Debian por accidente: solo con DYLANOS_KERNEL=debian.
KERNEL="$(dylanos_select_kernel "$CHROOT" "$KERNEL_FLAVOR")"
INITRD="initrd.img-${KERNEL#vmlinuz-}"
[[ -f "$CHROOT/boot/$INITRD" ]] || { echo "Falta initrd para $KERNEL" >&2; exit 1; }
install -m 0644 "$CHROOT/boot/$KERNEL" "$IMAGE/live/vmlinuz"
install -m 0644 "$CHROOT/boot/$INITRD" "$IMAGE/live/initrd.img"
cp "$WORK/packages.manifest" "$IMAGE/live/filesystem.packages"
mkdir -p "$IMAGE/boot/grub/themes/dylanos" "$IMAGE/boot/grub/fonts" "$IMAGE/.disk"
cp -a "$CHROOT/usr/share/grub/themes/dylanos/." "$IMAGE/boot/grub/themes/dylanos/"
if [[ -f "$CHROOT/usr/share/grub/unicode.pf2" ]]; then
    cp "$CHROOT/usr/share/grub/unicode.pf2" "$IMAGE/boot/grub/fonts/unicode.pf2"
fi
printf 'DylanOS %s amd64\n' "$VERSION" > "$IMAGE/.disk/info"
cat > "$IMAGE/boot/grub/grub.cfg" <<'EOF'
set default=0
# En el LIVE el menú GRUB es visible para elegir sesión antes de arrancar.
set timeout=3

# Sesión live DylanOS: arranque directo al escritorio Plasma en X11 (vista
# previa del sistema). El instalador oficial queda en el menú, pero NO se abre solo:
# el usuario decide cuándo instalar. live-config inicia la sesión gráfica con
# SDDM → plasmax11.desktop.
menuentry "DylanOS @VERSION@ — Sesión live (probar o instalar)" {
    linux /live/vmlinuz boot=live components hostname=dylanos username=dylan user-fullname="DylanOS Live" locales=es_ES.UTF-8 keyboard-layouts=latam quiet splash
    initrd /live/initrd.img
}

# Modo gráficos seguros: desactiva aceleración de hardware (QEMU/hardware antiguo)
menuentry "DylanOS @VERSION@ — Sesión live, gráficos seguros" {
    linux /live/vmlinuz boot=live components hostname=dylanos username=dylan user-fullname="DylanOS Live" locales=es_ES.UTF-8 keyboard-layouts=latam nomodeset vga=normal quiet splash
    initrd /live/initrd.img
}
EOF
sed -i "s/@VERSION@/$VERSION/g" "$IMAGE/boot/grub/grub.cfg"
grub-mkrescue -o "$OUTPUT.partial" "$IMAGE"
mv "$OUTPUT.partial" "$OUTPUT"
(cd "$ROOT" && sha256sum "$(basename "$OUTPUT")" > "$(basename "$OUTPUT").sha256")
echo "ISO creada: $OUTPUT"
