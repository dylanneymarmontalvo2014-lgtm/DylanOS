#!/usr/bin/env bash
# ==============================================================================
# DylanOS — VM QEMU con usuario propio sobre disco persistente (user_QEMU)
# ==============================================================================
# A diferencia de scripts/test_QEMU.sh (sesión live efímera), este script deja
# un DylanOS INSTALADO en un disco QCOW2 de 100 GB:
#
#   1. La primera vez instala el sistema del ISO actual en el disco virtual con
#      el instalador oficial de DylanOS (installer/dylanos-installer), sin pasar
#      por la sesión live ni por sus cuentas temporales.
#   2. Crea la cuenta dylanos_user con nombre completo «DylanOS_user», grupo
#      sudo y foto de perfil branding/logo.png (~/.face).
#   3. Arranca SIEMPRE desde el disco instalado: archivos, paquetes y ajustes
#      se conservan entre ejecuciones.
#
# La instalación se hace desde el equipo anfitrión sobre el disco del VM
# (NBD + namespace de montaje privado): nunca toca el arranque ni la NVRAM del
# host, y el sistema resultante arranca por BIOS (SeaBIOS de QEMU).
# ==============================================================================

set -euo pipefail

# parted, mkfs.* y udevadm viven en sbin: el PATH de una sesión gráfica no
# siempre lo incluye y el instalador los invoca por nombre.
export PATH="/usr/sbin:/sbin:/usr/local/sbin:$PATH"

SCRIPT_REAL="$(readlink -f "${BASH_SOURCE[0]}")"
ROOT="$(cd "$(dirname "$SCRIPT_REAL")/.." && pwd)"
QEMU_BIN="qemu-system-x86_64"
QEMU_IMG="qemu-img"
QEMU_NBD_BIN="qemu-nbd"
INSTALLER_BACKEND="$ROOT/installer/dylanos-installer/backend"
AVATAR="$ROOT/branding/logo.png"

# Cuenta del sistema instalado. El nombre de usuario Linux va en minúsculas
# (requisito de useradd); el nombre visible es VM_FULLNAME.
VM_NAME="DylanOS_user"
VM_USERNAME="dylanos_user"
VM_FULLNAME="DylanOS_user"
VM_HOSTNAME="dylanos-user"
VM_PASSWORD="${DYLANOS_VM_PASSWORD:-DylanOS26}"
VM_LANGUAGE="es_419"
VM_KEYBOARD="Español (Latinoamérica)"

# Disco persistente: 100 GB virtuales en formato QCOW2 (crecimiento dinámico).
DISK_SIZE="100G"
DISK_LABEL="100 GB"
if [[ -d "$ROOT/work" && -w "$ROOT/work" ]]; then
    VM_DIR="$ROOT/work/qemu"
else
    VM_DIR="$ROOT/.qemu"
fi
VM_DISK="$VM_DIR/dylanos-user-100g.qcow2"
INSTALL_MARKER="$VM_DIR/dylanos-user-installed"
INSTALL_LOG="$VM_DIR/dylanos-user-install.log"

VERSION="${DYLANOS_VERSION:-1.1.0-pre-beta}"
DEFAULT_ISO="$ROOT/DylanOS-${VERSION}-amd64.iso"

ISO_PATH=""
CUSTOM_ISO=""
RESET_DISK=false
DRY_RUN=false
BOOT_ONLY=false
LIVE_MODE=false
INSTALL_ONLY=false
INSTALL_RAN=false
NBD_DEV=""
NBD_CONNECTED=false
CONFIG_FILE=""
TMP_ROOT=""
HOST_CORES=0
VM_CORES=0
TOTAL_MEM_MB=0
VM_RAM_MB=0
KVM_FLAGS=()
DEVICE_FLAGS=()

show_help() {
    cat <<EOF
Uso: $(basename "$0") [OPCIONES] [RUTA_A_LA_ISO]

Arranca DylanOS en QEMU con un usuario propio sobre un disco persistente
de $DISK_LABEL (no es una sesión live):

  - Primera ejecución: instala el sistema actual del ISO en el disco y crea
    la cuenta $VM_USERNAME («$VM_FULLNAME») con la foto de perfil
    branding/logo.png.
  - Ejecuciones posteriores: arranca el sistema instalado, conservando todo.

Opciones:
  -r, --reset          Borra el disco y reinstala DylanOS desde cero.
  -i, --iso RUTA       Usa explícitamente esa imagen .iso.
      --boot           Arranca el disco tal como está, sin instalar nada.
      --live           Arranca el ISO en modo live con el disco conectado
                       (instalación manual desde el instalador gráfico).
      --install-only   Instala el sistema en el disco y termina sin arrancar.
      --dry-run        Muestra el plan y el comando de QEMU sin ejecutar nada.
  -h, --help           Muestra esta ayuda y termina.

Contraseña de la cuenta: variable DYLANOS_VM_PASSWORD (por defecto «DylanOS26»).

EOF
    exit 0
}

die() {
    echo "[-] $*" >&2
    exit 1
}

need_cmd() {
    command -v "$1" >/dev/null 2>&1 || die "Falta '$1' en el sistema anfitrión."
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            show_help
            ;;
        -r|--reset)
            RESET_DISK=true
            shift
            ;;
        -i|--iso)
            [[ $# -ge 2 ]] || die "La opción $1 necesita una ruta de ISO."
            CUSTOM_ISO="$2"
            shift 2
            ;;
        --boot)
            BOOT_ONLY=true
            shift
            ;;
        --live)
            LIVE_MODE=true
            shift
            ;;
        --install-only)
            INSTALL_ONLY=true
            shift
            ;;
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        -*)
            echo "[-] Opción desconocida: $1" >&2
            echo "    Usa --help para ver las opciones disponibles." >&2
            exit 1
            ;;
        *)
            if [[ -z "$CUSTOM_ISO" ]]; then
                CUSTOM_ISO="$1"
            fi
            shift
            ;;
    esac
done

# ------------------------------------------------------------------------------
# Limpieza: desconecta NBD y desmonta el sistema instalado pase lo que pase.
# ------------------------------------------------------------------------------
cleanup() {
    if [[ "$INSTALL_RAN" != true ]]; then
        return 0
    fi
    if [[ -n "$TMP_ROOT" && -d "$TMP_ROOT" ]]; then
        sudo umount "$TMP_ROOT" >/dev/null 2>&1 || true
        rmdir "$TMP_ROOT" >/dev/null 2>&1 || true
    fi
    if [[ "$NBD_CONNECTED" == true ]]; then
        sudo "$QEMU_NBD_BIN" --disconnect "$NBD_DEV" >/dev/null 2>&1 || true
        NBD_CONNECTED=false
    fi
    if [[ -n "$CONFIG_FILE" && -f "$CONFIG_FILE" ]]; then
        rm -f "$CONFIG_FILE"
    fi
    sudo rmdir /run/live/medium >/dev/null 2>&1 || true
    sudo rmdir /run/live >/dev/null 2>&1 || true
    sudo rmdir /target >/dev/null 2>&1 || true
}
trap cleanup EXIT

# ------------------------------------------------------------------------------
# Detección de la ISO actual
# ------------------------------------------------------------------------------
detect_iso() {
    if [[ -n "$CUSTOM_ISO" ]]; then
        [[ -f "$CUSTOM_ISO" ]] || die "La ISO indicada no existe: $CUSTOM_ISO"
        ISO_PATH="$CUSTOM_ISO"
        return 0
    fi
    if [[ -f "$DEFAULT_ISO" ]]; then
        ISO_PATH="$DEFAULT_ISO"
        return 0
    fi
    local candidate newest="" count=0
    for candidate in "$ROOT"/*.iso; do
        [[ -f "$candidate" ]] || continue
        count=$((count + 1))
        if [[ -z "$newest" || "$candidate" -nt "$newest" ]]; then
            newest="$candidate"
        fi
    done
    [[ -n "$newest" ]] || die "No se encontró ninguna ISO en $ROOT. Genera una o usa -i RUTA."
    if [[ $count -gt 1 ]]; then
        echo "[i] Hay $count ISO en la raíz; se usará la más reciente: $(basename "$newest")" >&2
        echo "    Usa -i RUTA para elegir otra explícitamente." >&2
    fi
    ISO_PATH="$newest"
}

# ------------------------------------------------------------------------------
# Recursos de la VM según el hardware físico (mismo criterio que test_QEMU)
# ------------------------------------------------------------------------------
compute_resources() {
    HOST_CORES=$(nproc 2>/dev/null || grep -c ^processor /proc/cpuinfo 2>/dev/null || echo 2)
    if [[ $HOST_CORES -ge 8 ]]; then
        VM_CORES=$((HOST_CORES / 2))
    elif [[ $HOST_CORES -ge 2 ]]; then
        VM_CORES=2
    else
        VM_CORES=1
    fi

    local total_kb=4194304
    if [[ -r /proc/meminfo ]]; then
        total_kb=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)
    fi
    TOTAL_MEM_MB=$((total_kb / 1024))

    if [[ $TOTAL_MEM_MB -ge 24000 ]]; then
        VM_RAM_MB=8192
    elif [[ $TOTAL_MEM_MB -ge 12000 ]]; then
        VM_RAM_MB=6144
    elif [[ $TOTAL_MEM_MB -ge 7000 ]]; then
        VM_RAM_MB=4096
    elif [[ $TOTAL_MEM_MB -ge 5000 ]]; then
        VM_RAM_MB=3072
    else
        VM_RAM_MB=2048
    fi
}

# Aceleración KVM y periféricos de la VM.
prepare_vm_devices() {
    if [[ ! -e /dev/kvm ]]; then
        need_cmd sudo
        if [[ "$DRY_RUN" != true ]]; then
            sudo modprobe kvm 2>/dev/null || true
            sudo modprobe kvm_intel 2>/dev/null || true
            sudo modprobe kvm_amd 2>/dev/null || true
        fi
    fi
    KVM_FLAGS=()
    if [[ -r /dev/kvm && -w /dev/kvm ]]; then
        KVM_FLAGS+=("-enable-kvm" "-cpu" "host")
    else
        KVM_FLAGS+=("-cpu" "max")
    fi

    local display_flags=()
    if [[ -n "${DISPLAY:-}" ]]; then
        display_flags=("-display" "gtk,show-cursor=on")
    else
        display_flags=("-display" "none" "-vnc" ":0")
    fi

    DEVICE_FLAGS=(
        "-m" "${VM_RAM_MB}M"
        "-smp" "$VM_CORES"
        "-vga" "virtio"
        "${display_flags[@]}"
        "-usb"
        "-device" "usb-tablet"
        "-netdev" "user,id=net0"
        "-device" "virtio-net-pci,netdev=net0"
    )
    if [[ -n "${PULSE_SERVER:-}" || -S "/run/user/$(id -u)/pulse/native" ]]; then
        DEVICE_FLAGS+=("-audiodev" "pa,id=snd0" "-device" "intel-hda" "-device" "hda-duplex,audiodev=snd0")
    fi
}

# ------------------------------------------------------------------------------
# Disco virtual de 100 GB
# ------------------------------------------------------------------------------
ensure_disk() {
    mkdir -p "$VM_DIR"
    if [[ -f "$VM_DISK" ]]; then
        echo "[i] Se reutiliza el disco existente: $VM_DISK"
        return 0
    fi
    echo "[+] Creando disco virtual de $DISK_SIZE (QCOW2, crecimiento dinámico)..."
    echo "    $VM_DISK"
    "$QEMU_IMG" create -f qcow2 "$VM_DISK" "$DISK_SIZE"
}

# ------------------------------------------------------------------------------
# Instalación real del sistema en el disco del VM
# ------------------------------------------------------------------------------
select_nbd() {
    local node
    for node in /sys/block/nbd*; do
        [[ -e "$node" ]] || continue
        if [[ ! -e "$node/pid" ]]; then
            NBD_DEV="/dev/$(basename "$node")"
            return 0
        fi
    done
    return 1
}

prepare_nbd() {
    sudo modprobe nbd max_part=16 >/dev/null 2>&1 || true
    local max_part=0
    if [[ -r /sys/module/nbd/parameters/max_part ]]; then
        max_part=$(cat /sys/module/nbd/parameters/max_part)
    fi
    if [[ "$max_part" -lt 1 ]]; then
        sudo modprobe -r nbd >/dev/null 2>&1 || true
        sudo modprobe nbd max_part=16
    fi
}

install_system() {
    echo "======================================================================"
    echo "[+] Instalando DylanOS en el disco persistente de $DISK_LABEL"
    echo "    ISO: $(basename "$ISO_PATH")"
    echo "    Cuenta: $VM_USERNAME ($VM_FULLNAME) — contraseña definida por DYLANOS_VM_PASSWORD"
    echo "    Esta instalación solo se repite con --reset."
    echo "======================================================================"
    echo "[i] Se pedirá la contraseña de sudo para escribir el disco virtual."
    echo "    La primera instalación tarda varios minutos (squashfs + GRUB)."

    need_cmd sudo
    need_cmd python3
    need_cmd unshare
    need_cmd "$QEMU_NBD_BIN"
    [[ -f "$INSTALLER_BACKEND/server.py" ]] \
        || die "Falta el instalador oficial en $INSTALLER_BACKEND/server.py."
    local tool
    for tool in unsquashfs parted mkfs.ext4 mkfs.vfat blkid lsblk udevadm chroot mount mountpoint; do
        need_cmd "$tool"
    done

    # El instalador oficial instala en /target del sistema en el que corre. Si
    # el anfitrión ya tuviera algo ahí, se aborta antes de tocar nada.
    if [[ -e /target ]]; then
        if mountpoint -q /target; then
            die "/target está montado en el anfitrión; desmóntalo antes de instalar la VM."
        fi
        if [[ -n "$(ls -A /target 2>/dev/null)" ]]; then
            die "/target existe y no está vacío en el anfitrión; vacíalo o renómbralo."
        fi
    fi

    sudo -v || die "Se necesitan privilegios de root para instalar el sistema en el disco virtual."
    INSTALL_RAN=true

    prepare_nbd
    select_nbd || die "No hay ningún dispositivo /dev/nbd libre. Cierra otras VM que usen NBD."
    echo "[i] Dispositivo NBD: $NBD_DEV"

    # El disco lo crea el usuario; NBD solo lo expone como bloque.
    sudo "$QEMU_NBD_BIN" --connect="$NBD_DEV" --format=qcow2 --discard=unmap "$VM_DISK" \
        || die "No se pudo conectar $VM_DISK a $NBD_DEV."
    NBD_CONNECTED=true

    # Configuración para el instalador oficial; el JSON se escribe con permisos
    # 0600 porque contiene la contraseña de la cuenta.
    CONFIG_FILE="$(mktemp "${TMPDIR:-/tmp}/dylanos-user-config.XXXXXX.json")"
    chmod 600 "$CONFIG_FILE"
    DYLANOS_VM_PASSWORD="$VM_PASSWORD" python3 - "$CONFIG_FILE" "$NBD_DEV" \
        "$VM_USERNAME" "$VM_FULLNAME" "$VM_HOSTNAME" "$VM_LANGUAGE" "$VM_KEYBOARD" <<'PY'
import json
import os
import sys

path, disk, username, fullname, hostname, language, keyboard = sys.argv[1:8]
config = {
    "disk": disk,
    "mode": "auto",
    "language": language,
    "keyboard": {"layout": keyboard, "variant": "", "model": ""},
    "user": {
        "username": username,
        "fullName": fullname,
        "hostname": hostname,
        "password": os.environ["DYLANOS_VM_PASSWORD"],
        "rootPassword": os.environ["DYLANOS_VM_PASSWORD"],
    },
}
with open(path, "w", encoding="utf-8") as handle:
    json.dump(config, handle)
PY

    # Namespace de montaje privado: el instalador monta /target y prueba GRUB
    # UEFI, pero nunca ve la NVRAM del anfitrión ni deja montajes en él.
    sudo env \
        DYLANOS_VM_BACKEND="$INSTALLER_BACKEND" \
        DYLANOS_VM_CONFIG="$CONFIG_FILE" \
        DYLANOS_VM_LOG="$INSTALL_LOG" \
        DYLANOS_VM_ISO="$ISO_PATH" \
        unshare --mount --propagation private bash -s <<'INSTALL'
set -euo pipefail
mkdir -p /sys/firmware/efi
mount -t tmpfs -o size=16m tmpfs /sys/firmware/efi
mkdir -p /run/live/medium
mount -o loop,ro "$DYLANOS_VM_ISO" /run/live/medium
python3 - <<'PY'
import json
import os
import sys
from pathlib import Path

sys.path.insert(0, os.environ["DYLANOS_VM_BACKEND"])
import server

server.LOG_PATH = Path(os.environ["DYLANOS_VM_LOG"])
config = json.loads(Path(os.environ["DYLANOS_VM_CONFIG"]).read_text(encoding="utf-8"))
print(f"[+] Instalador oficial: disco {config['disk']}, usuario {config['user']['username']}", flush=True)
server.perform_installation(config)
state = server.install_state
if state.get("status") != "complete":
    raise SystemExit(f"[-] La instalación falló: {state.get('error') or state.get('detail')}")
print("[✓] Sistema instalado en el disco virtual.", flush=True)
PY
INSTALL

    rm -f "$CONFIG_FILE"
    CONFIG_FILE=""

    finish_install

    # El namespace ya desmontó el ISO; los directorios vacíos son del host.
    sudo rmdir /run/live/medium >/dev/null 2>&1 || true
    sudo rmdir /run/live >/dev/null 2>&1 || true

    sudo "$QEMU_NBD_BIN" --disconnect "$NBD_DEV" >/dev/null 2>&1 || true
    NBD_CONNECTED=false

    {
        echo "installed_at=$(date -Iseconds)"
        echo "iso=$ISO_PATH"
        echo "user=$VM_USERNAME"
        echo "disk_size=$DISK_SIZE"
    } >"$INSTALL_MARKER"
    echo "[✓] Instalación completada. Disco persistente: $VM_DISK"
}

# Ajustes posteriores que el sistema instalado necesita y que no forman parte
# del instalador: foto de perfil, identidad propia y verificación de que no
# queden privilegios del live.
finish_install() {
    local root_dev mnt uid gid home fotos iconos sddm_gid
    root_dev=$(sudo lsblk -nlo PATH,LABEL "$NBD_DEV" 2>/dev/null | awk '$2 == "DylanOS" {print $1; exit}' || true)
    [[ -n "$root_dev" ]] || die "No se encontró la partición raíz del sistema instalado (LABEL=DylanOS)."

    mnt="$(mktemp -d "${TMPDIR:-/tmp}/dylanos-user-root.XXXXXX")"
    TMP_ROOT="$mnt"
    sudo mount "$root_dev" "$mnt"

    uid=$(awk -F: -v user="$VM_USERNAME" '$1 == user {print $3; exit}' "$mnt/etc/passwd")
    gid=$(awk -F: -v user="$VM_USERNAME" '$1 == user {print $4; exit}' "$mnt/etc/passwd")
    home="$mnt/home/$VM_USERNAME"
    if [[ -z "$uid" || -z "$gid" || ! -d "$home" ]]; then
        sudo umount "$mnt"
        rmdir "$mnt"
        TMP_ROOT=""
        die "El instalador no creó la cuenta $VM_USERNAME en el sistema instalado."
    fi

    if [[ -f "$AVATAR" ]]; then
        sudo install -m 0644 -o "$uid" -g "$gid" "$AVATAR" "$home/.face"
        sudo install -m 0644 -o "$uid" -g "$gid" "$AVATAR" "$home/.face.icon"
        echo "[+] Foto de perfil: ~/.face <- branding/logo.png"

        # El greeter corre como `sddm` y la casa del usuario es 0700: sin una
        # copia publicada, el login de DylanOS dibuja su silueta genérica.
        # Se publica en las dos rutas que consultan los greeters: el icono de
        # AccountsService (tema SDDM QML Main.qml) y la carpeta del helper.
        iconos="$mnt/var/lib/AccountsService/icons"
        fotos="$mnt/var/lib/dylanos/login-manager/fotos"
        sddm_gid=$(awk -F: '$1 == "sddm" {print $3; exit}' "$mnt/etc/group")
        sudo install -d -m 0755 -o root -g root "$iconos"
        sudo install -m 0644 -o root -g root "$AVATAR" "$iconos/$VM_USERNAME"
        sudo install -d -m 0750 -o root -g "${sddm_gid:-root}" "$fotos"
        sudo install -m 0640 -o root -g "${sddm_gid:-root}" "$AVATAR" "$fotos/$VM_USERNAME"
        echo "[+] Foto publicada para el login: $iconos/$VM_USERNAME"
    else
        echo "[!] No se encontró $AVATAR; la cuenta queda sin foto." >&2
    fi

    # Identidad única del sistema instalado: systemd la regenera al arrancar.
    if [[ -f "$mnt/etc/machine-id" ]]; then
        sudo truncate -s 0 "$mnt/etc/machine-id"
    fi
    if [[ -f "$mnt/var/lib/dbus/machine-id" ]]; then
        sudo truncate -s 0 "$mnt/var/lib/dbus/machine-id"
    fi

    # El autologin y el sudo sin contraseña del live no viajan al sistema
    # instalado (el instalador oficial ya elimina ambos).
    if grep -qs '^\[Autologin\]' "$mnt/etc/sddm.conf.d/10-dylanos.conf"; then
        echo "[!] Aviso: el sistema instalado conserva [Autologin] en SDDM." >&2
    fi

    sudo umount "$mnt"
    rmdir "$mnt"
    TMP_ROOT=""
}

# ------------------------------------------------------------------------------
# Arranque de la VM
# ------------------------------------------------------------------------------
boot_vm() {
    local media=() cmd=()
    media+=("-drive" "file=$VM_DISK,if=virtio,format=qcow2")
    if [[ "$LIVE_MODE" == true ]]; then
        media+=("-cdrom" "$ISO_PATH" "-boot" "menu=on,order=dc")
    else
        media+=("-boot" "menu=on,order=c")
    fi

    cmd=("$QEMU_BIN" "${KVM_FLAGS[@]}" "-name" "$VM_NAME" "${media[@]}" "${DEVICE_FLAGS[@]}")

    if [[ "$DRY_RUN" == true ]]; then
        echo "[i] --dry-run: comando de arranque calculado:"
        echo "    ${cmd[*]}"
        echo "[i] Modo --dry-run: no se inicia la máquina virtual."
        return 0
    fi

    echo "======================================================================"
    if [[ "$LIVE_MODE" == true ]]; then
        echo "[+] Iniciando sesión live con el disco de $DISK_LABEL conectado..."
    else
        echo "[+] Iniciando DylanOS instalado desde el disco persistente..."
        echo "    Usuario: $VM_USERNAME ($VM_FULLNAME)"
        echo "    Contraseña: la definida en DYLANOS_VM_PASSWORD (por defecto «DylanOS26»)"
    fi
    echo "    Disco: $VM_DISK"
    echo "    CPU: $VM_CORES núcleos · RAM: $VM_RAM_MB MB"
    echo "    Comando: ${cmd[*]}"
    echo "======================================================================"

    exec "${cmd[@]}"
}

# ------------------------------------------------------------------------------
# Flujo principal
# ------------------------------------------------------------------------------
need_cmd "$QEMU_BIN"
need_cmd "$QEMU_IMG"
compute_resources
prepare_vm_devices

if [[ "$LIVE_MODE" == true ]]; then
    detect_iso
    [[ -f "$VM_DISK" ]] || ensure_disk
    boot_vm
    exit 0
fi

if [[ "$BOOT_ONLY" == true ]]; then
    [[ -f "$VM_DISK" ]] || die "No existe ningún disco instalado en $VM_DISK."
    boot_vm
    exit 0
fi

if [[ "$RESET_DISK" == true ]]; then
    if [[ -f "$VM_DISK" ]]; then
        echo "[!] --reset: eliminando $VM_DISK y su marca de instalación..."
        rm -f "$VM_DISK" "$INSTALL_MARKER"
    fi
fi

if [[ -f "$VM_DISK" && -f "$INSTALL_MARKER" ]]; then
    echo "[i] Sistema ya instalado y persistente:"
    echo "    $VM_DISK"
    if [[ "$INSTALL_ONLY" == true ]]; then
        exit 0
    fi
    boot_vm
    exit 0
fi

if [[ -f "$VM_DISK" ]]; then
    # Disco sin marca: instalación interrumpida o sistema instalado a mano
    # desde la sesión live. Nunca se borra sin preguntar.
    echo "[!] Hay un disco en $VM_DISK pero no consta una instalación completada."
    answer=""
    if [[ -t 0 ]]; then
        read -r -p "¿Reinstalar y borrar su contenido? [s/N] " answer || answer=""
    fi
    case "$answer" in
        s|S|si|SI|sí|Sí|y|Y)
            echo "[!] Reinstalando desde cero..."
            rm -f "$VM_DISK" "$INSTALL_MARKER"
            ;;
        *)
            echo "[i] Se arranca el disco tal como está (usa --reset para reinstalar)."
            boot_vm
            exit 0
            ;;
    esac
fi

detect_iso

if [[ "$DRY_RUN" == true ]]; then
    echo "======================================================================"
    echo "[i] Plan de instalación (--dry-run):"
    echo "    ISO: $(basename "$ISO_PATH")"
    echo "    Disco: $VM_DISK ($DISK_LABEL)"
    echo "    Instalador: $INSTALLER_BACKEND/server.py (perform_installation)"
    echo "    Cuenta: $VM_USERNAME ($VM_FULLNAME) · hostname: $VM_HOSTNAME"
    echo "    Foto: $AVATAR -> ~/.face"
    echo "======================================================================"
    boot_vm
    exit 0
fi

ensure_disk
install_system

if [[ "$INSTALL_ONLY" == true ]]; then
    echo "[i] --install-only: el sistema queda instalado en $VM_DISK."
    exit 0
fi

boot_vm
