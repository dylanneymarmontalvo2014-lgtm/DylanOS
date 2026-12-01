# Instalación y pruebas de DylanOS

Esta guía recoge el proceso de arranque, instalación y validación del sistema tal como está integrado en el repositorio actual de DylanOS Crimson.

## Requisitos

- Host Debian/Ubuntu amd64 para construir la ISO.
- Al menos 25 GB de espacio libre para la imagen y el chroot.
- Acceso a `sudo`.
- Máquina virtual recomendada con 4 GB de RAM, 2 CPU y disco virtual de 32 GB para pruebas iniciales.

## Arranque live en máquina virtual

Para probar la ISO sin tocar el disco físico:

```bash
bash scripts/test.sh
qemu-img create -f qcow2 work/dylanos-test.qcow2 32G
qemu-system-x86_64 -enable-kvm -m 4096 -smp 2 \
  -cdrom DylanOS-1.1.0-pre-beta-amd64.iso -boot d \
  -drive file=work/dylanos-test.qcow2,format=qcow2 -vga virtio
```

Si tu sistema no expone `/dev/kvm`, elimina `-enable-kvm`. La emulación será más lenta, pero funciona.

La sesión live debe arrancar con el entorno de DylanOS y mostrar la experiencia visual Crimson con el escritorio Plasma customizado. El instalador puede lanzarse desde el escritorio o desde el acceso del menú del sistema.

## Sistema instalado persistente en QEMU

`scripts/user_QEMU.sh` (o `make user-vm`) crea una VM con DylanOS **instalado**, no una sesión live:

```bash
bash scripts/user_QEMU.sh          # instala (solo la primera vez) y arranca
bash scripts/user_QEMU.sh --reset  # borra el disco y reinstala
bash scripts/user_QEMU.sh --boot   # arranca el disco tal como está
bash scripts/user_QEMU.sh --live   # live con el disco conectado (instalación manual)
bash scripts/user_QEMU.sh --install-only  # solo instala en el disco, sin arrancar
```

- Disco QCOW2 de **100 GB** en `work/qemu/dylanos-user-100g.qcow2`: todo lo que
  hagas dentro se conserva entre ejecuciones.
- La primera ejecución instala el sistema del ISO actual con el instalador oficial
  (`installer/dylanos-installer`) sin pasar por la sesión live. La instalación se
  ejecuta desde el anfitrión sobre NBD dentro de un namespace de montaje privado:
  no toca el arranque ni la NVRAM del equipo físico.
- Cuenta `dylanos_user` (nombre visible «DylanOS_user»), en el grupo `sudo`, con foto
  de perfil `branding/logo.png` en `~/.face` (también en la pantalla de acceso). El
  acceso «Instalar DylanOS» que el escritorio live deja en el skel no se conserva en
  el sistema instalado.
- Contraseña: variable `DYLANOS_VM_PASSWORD` (por defecto `DylanOS26`).
- Registro de la instalación: `work/qemu/dylanos-user-install.log`.

## Instalación desde el instalador propio

El flujo actual del proyecto usa el instalador incluido en `installer/dylanos-installer` y no depende de Calamares. Antes de confirmar la instalación, revisa:

- tipo de disco
- particionado elegido
- idioma y teclado
- nombre de usuario y contraseña
- arranque UEFI/BIOS del sistema

> La instalación afecta el disco destino y debe hacerse con precaución. Para la primera prueba, se recomienda una máquina virtual o un disco externo no crítico.

## Validación funcional mínima

1. Arrancar la ISO en BIOS y UEFI.
2. Verificar el escritorio, panel, tema y fondo Crimson.
3. Comprobar la apertura de `dylanos-explorer`, `dylanos-store`, workspace y app center.
4. Probar la creación, renombrado y borrado de archivos.
5. Verificar notas y persistencia del panel de trabajo.
6. Comprobar la instalación de software desde DylanOS Store.
7. Instalar en un disco virtual y reiniciar sin la ISO.
8. Repetir prueba de audio, Wi‑Fi, suspensión y pantalla en hardware real.

## Validación local del repositorio

```bash
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -r apps/workspace/requirements-dev.txt
DYLANOS_PYTHON="$PWD/.venv/bin/python" bash scripts/check.sh
```

Este comando valida la base del proyecto con sintaxis, comprobaciones de shell y validaciones de staging/QML según el estado actual del repo.

## Construcción del ISO

```bash
bash scripts/build.sh
bash scripts/iso.sh
```

El proceso de build usa `scripts/build.sh` y `scripts/stage.py` para preparar el contenido del sistema, con salida en `work/chroot` y `work/iso`.

## Documentación relacionada

- [architecture.md](architecture.md)
- [roadmap.md](roadmap.md)
- [contributing.md](contributing.md)
