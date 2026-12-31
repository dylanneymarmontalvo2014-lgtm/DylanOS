#!/usr/bin/env python3
"""Install DylanOS into an explicit staging root, never the host."""
import argparse
import json
import os
from pathlib import Path
import shutil
import re

ROOT = Path(__file__).resolve().parent.parent
RECORDATORIOS_DE_EJEMPLO = [
    {"texto": "Estudiar para examen", "hecho": False},
    {"texto": "Editar video de DylanTube", "hecho": True},
    {"texto": "Revisar proyecto DylanOS", "hecho": False},
    {"texto": "Entrenar", "hecho": False},
]


def install_login_manager(dest: Path, copy, write, remove) -> None:
    """Instala el DylanOS Login Manager como greeter de SDDM.

    SDDM no permite configurar otro binario de greeter: siempre lanza
    `/usr/bin/sddm-greeter-qt6`. Para que el tema HTML sea el login real sin
    reescribirlo, ese nombre pasa a ser un lanzador de DylanOS y el binario
    original se conserva como `sddm-greeter-qt6.sddm-original`. Si el tema
    activo no es DylanOS, el lanzador delega en el original, así que una
    configuración de SDDM cambiada a mano sigue funcionando.

    Es idempotente sobre un chroot reutilizado: no vuelve a tocar el binario
    original si ya existe el respaldo y reescribe siempre el lanzador.
    """
    # Código del host y de sus datos.
    copy("apps/dylanos-login-manager/host", "/usr/share/dylanos/login-manager/host")
    copy("apps/dylanos-login-manager/catalog", "/usr/share/dylanos/login-manager/catalog")
    (dest / "usr/share/dylanos/login-manager/host/dylanos-login-greeter.py").chmod(0o755)

    # Helper privilegiado (lista blanca, invocado por polkit).
    copy("apps/dylanos-login-manager/helper/dylanos-login-helper.py",
         "/usr/lib/dylanos/dylanos-login-helper")
    (dest / "usr/lib/dylanos/dylanos-login-helper").chmod(0o755)

    # Lanzador del greeter. El binario de SDDM vive aparte y no se toca.
    write("/usr/bin/dylanos-login-greeter", '''#!/bin/sh
# Host del DylanOS Login Manager: sirve el tema HTML y habla el protocolo de
# SDDM, de modo que la autenticación es PAM real.
#
# Las rutas se resuelven junto al propio lanzador (no fijas en /usr) para que
# el mismo guion funcione en el sistema instalado (/usr/bin → /) y en una
# imagen de prueba (<destino>/usr/bin → <destino>).
base=$(cd "${0%/*}/../.." 2>/dev/null && pwd) || base=
host="$base/usr/share/dylanos/login-manager/host/dylanos-login-greeter.py"
original="$base/usr/bin/sddm-greeter-qt6.sddm-original"

tema=""
previo=""
for argumento in "$@"; do
    [ "$previo" = "--theme" ] && tema="$argumento"
    previo="$argumento"
done
# Forma larga --theme=<ruta>: se queda con lo que sigue al signo igual.
for argumento in "$@"; do
    case "$argumento" in
        --theme=*) tema="${argumento#--theme=}" ;;
    esac
done

lanzar_host() {
    if [ -r "$host" ]; then
        exec /usr/bin/python3 "$host" "$@"
    fi
    echo "dylanos-login-greeter: falta $host" >&2
    exit 1
}

case "$tema" in
    ""|*DylanOS-Crimson*) lanzar_host "$@" ;;
esac

# Cualquier otro tema se sirve con el greeter de siempre.
if [ -x "$original" ]; then
    exec "$original" "$@"
fi
lanzar_host "$@"
''', 0o755)

    # Sustitución del greeter de SDDM (idempotente).
    original = dest / "usr/bin/sddm-greeter-qt6"
    respaldo = dest / "usr/bin/sddm-greeter-qt6.sddm-original"
    if original.is_file() and not original.is_symlink() and not respaldo.exists():
        shutil.copy2(original, respaldo)
        respaldo.chmod(0o755)
    enlace = dest / "usr/bin/sddm-greeter-qt6"
    if enlace.is_symlink() or enlace.exists():
        enlace.unlink()
    enlace.symlink_to("dylanos-login-greeter")

    # Configuración del login: la plantilla del tema, sin pisar la del usuario.
    ajustes = dest / "etc/dylanos/login-manager.json"
    ajustes.parent.mkdir(parents=True, exist_ok=True)
    plantilla = ROOT / "themes/sddm/DylanOS-Crimson/web/config/variables.json"
    if plantilla.is_file() and not ajustes.exists():
        shutil.copy2(plantilla, ajustes)
    # Plantillas anteriores traían los recordatorios de ejemplo del prototipo y
    # el login los mostraba como si fueran del usuario. Solo se vacía esa lista
    # exacta: lo que haya escrito el usuario no se toca.
    try:
        configuracion = json.loads(ajustes.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        configuracion = None
    if isinstance(configuracion, dict) and configuracion.get("recordatorios") == RECORDATORIOS_DE_EJEMPLO:
        configuracion["recordatorios"] = []
        ajustes.write_text(json.dumps(configuracion, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    ajustes.chmod(0o644)

    # Fotos de perfil publicadas para el greeter (no puede leer ~/.face).
    fotos = dest / "var/lib/dylanos/login-manager/fotos"
    fotos.mkdir(parents=True, exist_ok=True)
    fotos.chmod(0o750)
    cache = dest / "var/cache/dylanos/login-manager"
    cache.mkdir(parents=True, exist_ok=True)
    cache.chmod(0o755)

    # Política de polkit: solo el greeter usa el helper sin autenticarse.
    write("/usr/share/polkit-1/actions/org.dylanos.login-helper.policy", '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE policyconfig PUBLIC "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/PolicyKit/1.0/policyconfig.dtd">
<policyconfig>
  <vendor>DylanOS</vendor>
  <action id="org.dylanos.login-helper.red">
    <description>Encender o apagar la red desde el login</description>
    <message>DylanOS necesita permiso para cambiar el estado de la red antes de iniciar sesión.</message>
    <defaults>
      <allow_any>auth_admin</allow_any>
      <allow_inactive>no</allow_inactive>
      <allow_active>auth_admin</allow_active>
    </defaults>
    <annotate key="org.freedesktop.policykit.exec.path">/usr/lib/dylanos/dylanos-login-helper</annotate>
  </action>
  <action id="org.dylanos.login-helper.foto">
    <description>Publicar la foto de perfil para el login</description>
    <message>DylanOS necesita permiso para publicar la foto de perfil antes de iniciar sesión.</message>
    <defaults>
      <allow_any>auth_admin</allow_any>
      <allow_inactive>no</allow_inactive>
      <allow_active>auth_admin</allow_active>
    </defaults>
    <annotate key="org.freedesktop.policykit.exec.path">/usr/lib/dylanos/dylanos-login-helper</annotate>
  </action>
</policyconfig>
''')

    # El fondo de la pantalla de bloqueo, en el catálogo del sistema para que
    # Configuration pueda elegirlo como cualquier otro fondo.
    if (ROOT / "branding/wallpapers/dylanos-lock.png").is_file():
        copy("branding/wallpapers/dylanos-lock.png",
             "/usr/share/wallpapers/DylanOS/dylanos-lock.png")

    # Artefactos de versiones anteriores que ya no se envían.
    remove("/usr/share/dylanos/login-manager/dylanos-login-greeter.py")
    remove("/usr/share/dylanos/login-manager/variables.json")


def stage(destination, installer_dist=None, version=None):
    dest = Path(destination).resolve()
    if dest == Path("/") or dest == ROOT or dest in ROOT.parents:
        raise ValueError("El destino debe ser un directorio de staging independiente.")
    dest.mkdir(parents=True, exist_ok=True)

    def readable_mode(path):
        """Modo que debe tener un archivo instalado, sin heredar el del checkout.

        El checkout puede tener archivos en 0600 (por ejemplo tras un editor que
        escribe con umask restrictivo). Si eso llega al sistema, el usuario dylan
        no puede leer main.qml del dock y Plasma descarta el applet con
        «Permission denied»: el dock se queda sin apps. Todo lo instalado debe ser
        legible por cualquiera; el bit de ejecución solo se conserva si el origen
        ya lo tenía.
        """
        return 0o755 if path.stat().st_mode & 0o111 else 0o644

    def copy(source, target):
        # El frontend recién compilado se copia abajo desde installer_dist;
        # no intentes leer un dist viejo o inexistente dentro del checkout.
        source, target = ROOT / source, dest / target.lstrip("/")
        if source == ROOT / "installer/dylanos-installer/dist":
            if installer_dist is not None:
                return
            if not source.is_dir() and target.is_dir():
                # iso.sh re-stages after build; keep the fresh frontend already
                # copied from /tmp when the checkout intentionally has no dist.
                return
            if not source.is_dir():
                # Static staging/tests can run before npm has built the frontend.
                return
        target.parent.mkdir(parents=True, exist_ok=True)
        if source.is_dir():
            # copy2 conserva el modo del origen: un directorio 0700 en el
            # checkout dejaría el contenido inaccesible en el sistema.
            shutil.copytree(source, target, dirs_exist_ok=True, ignore=shutil.ignore_patterns("__pycache__", "*.pyc", "tests"))
            for dirpath, dirnames, filenames in os.walk(target):
                base = Path(dirpath)
                base.chmod(0o755)
                for name in dirnames:
                    (base / name).chmod(0o755)
                for name in filenames:
                    entry = base / name
                    if entry.is_symlink():
                        continue
                    origin = source / entry.relative_to(target)
                    entry.chmod(readable_mode(origin if origin.exists() else entry))
        else:
            real = source.resolve() if source.is_symlink() else source
            shutil.copy2(real, target)
            target.chmod(readable_mode(real))

    def write(target, text, mode=0o644):
        target = dest / target.lstrip("/")
        target.parent.mkdir(parents=True, exist_ok=True)
        if target.exists():
            target.chmod(0o644)
        target.write_text(text, encoding="utf-8")
        target.chmod(mode)
    def remove(target):
        """Borra un artefacto obsoleto del staging anterior, si existe.

        El staging debe ser idempotente sobre un chroot reutilizado
        (`build.sh --resume`): solo escribir no basta, porque los archivos de
        versiones anteriores permanecerían y provocarían el comportamiento
        viejo (por ejemplo, un autostart del instalador ya eliminado).
        """
        target_path = dest / target.lstrip("/")
        if target_path.is_symlink() or target_path.is_file():
            target_path.unlink()
        elif target_path.is_dir():
            shutil.rmtree(target_path, ignore_errors=True)



    remove("/usr/share/dylanos/gaming")
    remove("/usr/share/dylanos/iot")
    install_login_manager(dest, copy, write, remove)
    for source, target in [
        ("apps/workspace", "/usr/share/dylanos/workspace"),
        ("branding/logo.png", "/usr/share/icons/hicolor/512x512/apps/distributor-logo-dylanos.png"),
        ("branding/icons/dylanos-store.png", "/usr/share/icons/hicolor/512x512/apps/dylanos-store.png"),
        ("branding/icons/dylanos-process.svg", "/usr/share/icons/hicolor/scalable/apps/dylanos-process.svg"),
        ("apps/dylanos-widgets/assets/org.dylanos.widgets.svg", "/usr/share/icons/hicolor/scalable/apps/org.dylanos.widgets.svg"),
        ("apps/dylanos-process/org.dylanos.process.metainfo.xml", "/usr/share/metainfo/org.dylanos.process.metainfo.xml"),
        ("branding/wallpapers/dylanos-default.png", "/usr/share/wallpapers/DylanOS/dylanos-default.png"),
        ("branding/wallpapers/DylanOS-Dark.png", "/usr/share/wallpapers/DylanOS/DylanOS-Dark.png"),
        ("branding/wallpapers/DylanOS-Light.png", "/usr/share/wallpapers/DylanOS/DylanOS-Light.png"),
        ("scripts/dylanos-theme-wallpaper", "/usr/bin/dylanos-theme-wallpaper"),
        ("themes/colors", "/usr/share/color-schemes"),
        ("themes/gtk/DylanOS-Crimson-Light", "/usr/share/themes/DylanOS-Crimson-Light"),
        ("themes/gtk/DylanOS-Crimson", "/usr/share/themes/DylanOS-Crimson"),
        ("themes/icons/DylanIcons-Crimson", "/usr/share/icons/DylanIcons-Crimson"),
        ("themes/plasma/DylanOS-Crimson", "/usr/share/plasma/desktoptheme/DylanOS-Crimson"),
        ("themes/plasma/DylanOS-Crimson-Glass", "/usr/share/plasma/desktoptheme/DylanOS-Crimson-Glass"),
        ("themes/aurorae/shared", "/usr/share/aurorae/themes/shared"),
        ("themes/aurorae/DylanOS-Crimson", "/usr/share/aurorae/themes/DylanOS-Crimson"),
        ("themes/aurorae/DylanOS-Crimson-Glass", "/usr/share/aurorae/themes/DylanOS-Crimson-Glass"),
        ("themes/aurorae/DylanOS-Crimson-Light", "/usr/share/aurorae/themes/DylanOS-Crimson-Light"),
        ("themes/aurorae/DylanOS-Crimson-Glass-Light", "/usr/share/aurorae/themes/DylanOS-Crimson-Glass-Light"),
        ("themes/kwin/effects/dylanos-desktop-reveal", "/usr/share/kwin/effects/dylanos-desktop-reveal"),
        ("themes/lookandfeel/org.dylanos.crimson", "/usr/share/plasma/look-and-feel/org.dylanos.crimson"),
        ("themes/sddm/DylanOS-Crimson", "/usr/share/sddm/themes/DylanOS-Crimson"),
        ("themes/grub/DylanOS-Grub", "/usr/share/grub/themes/dylanos"),
        ("themes/plymouth/DylanOS-Plymouth", "/usr/share/plymouth/themes/dylanos"),
        ("branding/logo.png", "/usr/share/plymouth/themes/dylanos/logo.png"),
        ("configs/plasma/skel", "/etc/skel/.config"),
        ("branding/wallpapers/DylanOS-Dark.png", "/usr/share/grub/themes/dylanos/background.png"),
        ("apps/dylanos-spotlight", "/usr/share/dylanos/spotlight"),
        ("apps/com.dylanos.activeapp", "/usr/share/plasma/plasmoids/com.dylanos.activeapp"),
        ("apps/com.dylanos.topclock", "/usr/share/plasma/plasmoids/com.dylanos.topclock"),
        ("apps/com.dylanos.dock", "/usr/share/plasma/plasmoids/com.dylanos.dock"),
        ("apps/com.dylanos.search", "/usr/share/plasma/plasmoids/com.dylanos.search"),
        # Diseño Órbita: la isla negra de arriba y el reloj en anillo.
        ("apps/com.dylanos.isla", "/usr/share/plasma/plasmoids/com.dylanos.isla"),
        ("apps/com.dylanos.orbita", "/usr/share/plasma/plasmoids/com.dylanos.orbita"),
        ("apps/com.dylanos.desktop-shortcuts", "/usr/share/plasma/plasmoids/com.dylanos.desktop-shortcuts"),
        ("apps/dylanos-control-center", "/usr/share/plasma/plasmoids/com.dylanos.controlcenter"),
        # DylanOS Widgets: los plasmoides del escritorio y su librería QML
        # compartida. El layout por defecto NO se crea aquí: depende de si la
        # sesión es live o instalada y lo decide scripts/dylanos-widget-layout
        # en el primer inicio de sesión de cada usuario.
        ("apps/dylanos-widgets-clock", "/usr/share/plasma/plasmoids/com.dylanos.widgets.clock"),
        ("apps/dylanos-widgets-calendar", "/usr/share/plasma/plasmoids/com.dylanos.widgets.calendar"),
        ("apps/dylanos-widgets-weather", "/usr/share/plasma/plasmoids/com.dylanos.widgets.weather"),
        ("apps/dylanos-widgets-battery", "/usr/share/plasma/plasmoids/com.dylanos.widgets.battery"),
        ("apps/dylanos-widgets-resources", "/usr/share/plasma/plasmoids/com.dylanos.widgets.resources"),
        ("apps/dylanos-widgets-network", "/usr/share/plasma/plasmoids/com.dylanos.widgets.network"),
        ("apps/dylanos-widgets-notes", "/usr/share/plasma/plasmoids/com.dylanos.widgets.notes"),
        ("apps/dylanos-widgets-media", "/usr/share/plasma/plasmoids/com.dylanos.widgets.media"),
        ("apps/dylanos-widgets-calculator", "/usr/share/plasma/plasmoids/com.dylanos.widgets.calculator"),
        ("apps/dylanos-widgets-shortcuts", "/usr/share/plasma/plasmoids/com.dylanos.widgets.shortcuts"),
        ("apps/dylanos-widgets-photos", "/usr/share/plasma/plasmoids/com.dylanos.widgets.photos"),
        ("apps/dylanos-widgets-screenshot", "/usr/share/plasma/plasmoids/com.dylanos.widgets.screenshot"),
        ("apps/dylanos-widgets-clipboard", "/usr/share/plasma/plasmoids/com.dylanos.widgets.clipboard"),
        ("apps/dylanos-widgets-todo", "/usr/share/plasma/plasmoids/com.dylanos.widgets.todo"),
        ("apps/dylanos-widgets-worldclock", "/usr/share/plasma/plasmoids/com.dylanos.widgets.worldclock"),
        ("apps/dylanos-widgets-pomodoro", "/usr/share/plasma/plasmoids/com.dylanos.widgets.pomodoro"),
        ("apps/dylanos-widgets-disk", "/usr/share/plasma/plasmoids/com.dylanos.widgets.disk"),
        ("apps/dylanos-widgets-updates", "/usr/share/plasma/plasmoids/com.dylanos.widgets.updates"),
        ("apps/dylanos-widgets-info", "/usr/share/plasma/plasmoids/com.dylanos.widgets.info"),
        ("apps/dylanos-widgets-nextevent", "/usr/share/plasma/plasmoids/com.dylanos.widgets.nextevent"),
        ("scripts/dylanos-widget-layout", "/usr/lib/dylanos/dylanos-widget-layout"),
        ("scripts/dylanos-widget-snapshot", "/usr/lib/dylanos/dylanos-widget-snapshot"),
        ("scripts/dylanos-sync-welcome-wallpaper", "/usr/lib/dylanos/dylanos-sync-welcome-wallpaper"),
        ("packages/gaming/catalog.json", "/usr/share/dylanos/gaming/catalog.json"),
        ("packages/gaming/profiles", "/usr/share/dylanos/gaming/profiles"),
        ("packages/gaming/overlay", "/usr/share/dylanos/gaming/overlay"),
        ("packages/iot/catalog.json", "/usr/share/dylanos/iot/catalog.json"),
        ("packages/iot/profiles", "/usr/share/dylanos/iot/profiles"),
        ("packages/gaming/polkit/org.dylanos.gaming.policy", "/usr/share/polkit-1/actions/org.dylanos.gaming.policy"),
        ("apps/dylanos-configuration/helper/dylanos-gaming-helper.py", "/usr/lib/dylanos/dylanos-gaming-helper.py"),
        ("installer/dylanos-installer/dist", "/usr/share/dylanos/installer/dist"),
        ("installer/dylanos-installer/backend", "/usr/share/dylanos/installer/backend"),
        ("installer/dylanos-installer/native", "/usr/share/dylanos/installer/native"),
        ("configs/kitty/kitty.conf", "/etc/skel/.config/kitty/kitty.conf"),
        ("configs/kitty/kitty.conf", "/etc/xdg/kitty/kitty.conf"),
        ("configs/neofetch/config.conf", "/etc/skel/.config/neofetch/config.conf"),
        ("configs/neofetch/config.conf", "/etc/xdg/neofetch/config.conf"),
        ("branding/logo.png", "/usr/share/dylanos/neofetch/logo.png"),
        # Asset canónico del sistema: los logos del checkout son enlaces a
        # branding/logo.png y el staging los materializa (neofetch, workspace,
        # control center y splash leen esta copia real, no un symlink).
        ("branding/logo.png", "/usr/share/dylanos/branding/logo.png"),
        ("configs/bash/dylanos.bashrc", "/etc/skel/.bashrc"),
        ("configs/bash/dylanos-ghost.sh", "/usr/share/dylanos/shell/dylanos-ghost.sh"),
        ("configs/bash/dylanos-ozi.sh", "/usr/share/dylanos/shell/dylanos-ozi.sh"),
        ("apps/ozi-flappy/ozi-flappy.py", "/usr/lib/dylanos/ozi-flappy.py"),
        ("MAINTAINERS.txt", "/usr/share/dylanos/MAINTAINERS.txt"),
        ("branding/icons/dylanos-console.svg", "/usr/share/icons/hicolor/scalable/apps/dylanos-console.svg"),
        ("branding/icons/dylanos-console.png", "/usr/share/icons/hicolor/512x512/apps/dylanos-console.png"),
        # ThemeTokens: módulo QML compartido para tokens visuales
        ("scripts/theme-tokens/ThemeTokens", "/usr/share/dylanos/qml/ThemeTokens"),
        # Explorer, Configuration y Process lo importan desde qrc: debe estar en
        # la ruta QML predeterminada de Qt o sus ventanas no cargan.
        ("scripts/theme-tokens/ThemeTokens", "/usr/lib/x86_64-linux-gnu/qt6/qml/ThemeTokens"),
    ]:
        copy(source, target)
    # Publicar el lanzador de Browser solo cuando su runtime está instalado.
    if (dest / "usr/lib/dylanos-browser/dylanos-browser").is_file():
        copy("apps/dylanos-browser/debian/org.dylanos.browser.desktop",
             "/usr/share/applications/org.dylanos.browser.desktop")
        copy("apps/dylanos-browser/debian/dylanos-browser.svg",
             "/usr/share/icons/hicolor/scalable/apps/dylanos-browser.svg")
    else:
        remove("/usr/share/applications/org.dylanos.browser.desktop")
        remove("/usr/share/icons/hicolor/scalable/apps/dylanos-browser.svg")
    legacy_lf = dest / "usr/share/plasma/lookandfeel/org.dylanos.crimson"
    if legacy_lf.is_dir() and not legacy_lf.is_symlink():
        shutil.rmtree(legacy_lf)
    if not legacy_lf.exists() and not legacy_lf.is_symlink():
        legacy_lf.parent.mkdir(parents=True, exist_ok=True)
        try:
            legacy_lf.symlink_to("../look-and-feel/org.dylanos.crimson")
        except FileExistsError:
            pass
    if installer_dist is not None:
        source = Path(installer_dist).resolve()
        index = source / "index.html"
        if not index.is_file() or index.stat().st_size == 0:
            raise FileNotFoundError(
                f"Falta index.html no vacío del frontend del instalador en {source}"
            )
        target = dest / "usr/share/dylanos/installer/dist"
        if target.exists():
            shutil.rmtree(target)
        shutil.copytree(source, target)
    globals_path = dest / "etc/skel/.config/kdeglobals"
    scheme = (ROOT / "themes/colors/DylanOSDark.colors").read_text()
    with globals_path.open("a") as handle:
        handle.write("\n" + scheme[scheme.index("[Colors:"):])
    write("/usr/bin/dylanos", '#!/bin/sh\nexec /usr/bin/python3 /usr/share/dylanos/workspace/main.py "$@"\n', 0o755)
    write("/usr/bin/about", '#!/usr/bin/python3\n"""Show DylanOS maintainers from the project\'s maintained credits file."""\nfrom pathlib import Path\nimport os\nimport re\nimport sys\n\nMAINTAINERS = Path(os.environ.get("DYLANOS_MAINTAINERS_FILE", "/usr/share/dylanos/MAINTAINERS.txt"))\ntry:\n    text = MAINTAINERS.read_text(encoding="utf-8")\nexcept OSError as error:\n    print(f"about: no se pudo leer la lista de mantenedores: {error}", file=sys.stderr)\n    raise SystemExit(1)\nlines = text.splitlines()\nnames = [lines[i + 2].strip() for i in range(len(lines) - 2) if lines[i].strip() == "MANTENEDOR" and lines[i + 1] and set(lines[i + 1]) == {"-"} and lines[i + 2].strip()]\nif not names:\n    print("about: no hay mantenedores registrados.", file=sys.stderr)\n    raise SystemExit(1)\nif len(names) == 1:\n    creditos = names[0]\nelse:\n    creditos = ", ".join(names[:-1]) + " y " + names[-1]\nprint("Gracias a " + creditos + ", podemos mantener este bonito sistema.")\n', 0o755)
    write("/usr/bin/dylanos-spotlight", '#!/bin/sh\nexec /usr/bin/python3 /usr/share/dylanos/spotlight/main.py "$@"\n', 0o755)
    write("/usr/lib/dylanos/dylanos-gaming-helper", '#!/bin/sh\nexec /usr/bin/python3 /usr/lib/dylanos/dylanos-gaming-helper.py "$@"\n', 0o755)
    write("/usr/share/applications/org.dylanos.spotlight.desktop", "[Desktop Entry]\nType=Application\nName=DylanOS Spotlight\nGenericName=Búsqueda rápida\nComment=Buscar aplicaciones, proyectos, archivos y cálculos\nExec=dylanos-spotlight\nIcon=system-search\nTerminal=false\nCategories=Utility;\nStartupNotify=false\n")
    write("/usr/bin/dylanos-installer", '''#!/bin/sh
# Instalador nativo de DylanOS: ventana propia de escritorio (Qt WebEngine).
# Ejecuta la aplicación nativa, que arranca su propio backend REST local;
# nunca se abre un navegador externo.
exec /usr/bin/python3 /usr/share/dylanos/installer/native/main.py "$@"
''', 0o755)
    write("/usr/share/applications/dylanos-installer.desktop", "[Desktop Entry]\nType=Application\nName=Instalar DylanOS\nComment=Asistente oficial de instalación de DylanOS\nExec=/usr/bin/dylanos-installer\nTryExec=/usr/bin/dylanos-installer\nIcon=distributor-logo-dylanos\nTerminal=false\nCategories=System;\nStartupNotify=true\nStartupWMClass=dylanos-installer\n")
    # El instalador permanece en el menú; el escritorio live no muestra lanzadores.
    # Retirar copias de staging anterior para mantener la operación idempotente.
    remove("/etc/skel/Desktop/instalar-dylanos.desktop")
    remove("/etc/skel/Escritorio/instalar-dylanos.desktop")
    # El instalador ya NO se autoejecuta en la sesión live (es un escritorio de
    # vista previa). Se elimina la entrada de autostart de builds anteriores:
    # sin este borrado, un chroot reutilizado la conservaría y el instalador
    # seguiría abriéndose solo.
    remove("/etc/xdg/autostart/dylanos-installer.desktop")
    # La tienda nativa (dylanos-store) reemplaza a plasma-discover: los
    # chroots reutilizados pueden conservar entradas obsoletas de Discover.
    remove("/usr/share/applications/org.kde.discover.desktop")
    remove("/usr/share/applications/org.kde.discover.urlhandler.desktop")
    remove("/usr/share/applications/org.kde.discover.snap.desktop")
    remove("/usr/share/applications/org.kde.discover.apt.urlhandler.desktop")
    remove("/usr/share/applications/org.kde.discover.notifier.desktop")
    remove("/usr/share/applications/plasma-discover.desktop")
    remove("/etc/xdg/autostart/org.kde.discover.notifier.desktop")
    # DylanOS Process es el único monitor. Se retiran los lanzadores y el
    # ejecutable upstream de chroots reutilizados; sus metadatos administrados
    # por APT pueden permanecer sin exponer una segunda aplicación.
    remove("/usr/share/applications/org.kde.plasma-systemmonitor.desktop")
    remove("/usr/share/applications/plasma-systemmonitor.desktop")
    remove("/usr/bin/plasma-systemmonitor")
    # El escritorio beta no envía el antiguo muro de widgets. Borrarlo de
    # chroots reutilizados evita que Plasma pueda restaurarlo por id.
    remove("/usr/share/plasma/plasmoids/com.dylanos.dashboard")
    # Un solo explorador y una sola calculadora: los .desktop de dolphin y
    # kcalc no deben existir (build.sh purga los paquetes; esto cubre chroots
    # reutilizados de builds anteriores).
    remove("/usr/share/applications/org.kde.dolphin.desktop")
    remove("/usr/share/applications/org.kde.kcalc.desktop")
    # DylanOS Console (Kitty) sustituye a Konsole y al lanzador genérico de Kitty.
    remove("/usr/share/applications/org.kde.konsole.desktop")
    remove("/usr/share/applications/konsole.desktop")
    # Artefactos de Konsole/fastfetch en chroots reutilizados.
    remove("/etc/skel/.config/konsolerc")
    remove("/etc/skel/.local/share/konsole/DylanOS.profile")
    remove("/etc/skel/.local/share/konsole/DylanOS-Crimson.colorscheme")
    remove("/etc/skel/.config/fastfetch/config.jsonc")
    remove("/usr/share/dylanos/fastfetch/logo.txt")
    # Builds intermedios deshabilitaron KWallet en el skel. El backend debe
    # seguir disponible para plasma-nm y KIO, aunque su gestor esté oculto.
    remove("/etc/skel/.config/kwalletrc")
    # DylanOS Configuration sustituye al lanzador del workspace "Ajustes DylanOS"
    # (dylanos --page settings): la entrada obsoleta no debe volver a aparecer.
    remove("/usr/share/applications/org.dylanos.settings.desktop")
    # "Archivos" siempre es DylanOS Explorer (binario real). La entrada
    # org.dylanos.files.desktop de builds anteriores abría el workspace en su
    # página de archivos en lugar del gestor: es un artefacto obsoleto y no
    # debe volver a aparecer en chroots reutilizados.
    remove("/usr/share/applications/org.dylanos.files.desktop")
    # "Configuración del sistema" desde CUALQUIER otra aplicación (bandeja de
    # Plasma, menús contextuales, el panel de control, apps GTK/Qt) terminaba en
    # el centro de KDE: kde-cli-tools instala /usr/bin/plasma-open-settings, que
    # ejecuta systemsettings. DylanOS Configuration es el único centro de
    # configuración, así que ese punto de entrada se sustituye por el nuestro.
    # Es idempotente: si el chroot ya lo trae, se reescribe igual.
    if (dest / "usr/bin/plasma-open-settings").exists():
        write("/usr/bin/plasma-open-settings",
              "#!/bin/sh\n"
              "# Sustituye el lanzador de KDE Settings: DylanOS Configuration es el\n"
              "# único centro de configuración del sistema.\n"
              "if [ -x /usr/bin/dylanos-configuration ]; then\n"
              "    exec /usr/bin/dylanos-configuration \"$@\"\n"
              "fi\n"
              "exec /usr/bin/systemsettings \"$@\"\n",
              0o755)
    # Mismo problema por la puerta de atrás: el binario systemsettings sigue en la
    # imagen (aportaba kcmshell6, que ahora viene de libkf6kcmutils-bin) y
    # cualquier cosa que lo invoque —«Configurar escritorio», la bandeja, el menú
    # de inicio, un KCM con Exec=systemsettings— abre el centro de KDE. Se
    # conserva como wrapper hacia DylanOS Configuration para no romper a quien lo
    # llame por nombre. El binario real queda accesible como systemsettings.kde
    # solo si hiciera falta depurar.
    real_settings = dest / "usr/bin/systemsettings"
    if real_settings.exists() and not real_settings.is_symlink():
        backup = dest / "usr/bin/systemsettings.kde"
        if not backup.exists():
            shutil.copy2(real_settings, backup)
            backup.chmod(0o755)
        write("/usr/bin/systemsettings",
              "#!/bin/sh\n"
              "# DylanOS Configuration es el único centro de configuración. El centro\n"
              "# de KDE se conserva en systemsettings.kde solo para depuración.\n"
              "if [ -x /usr/bin/dylanos-configuration ]; then\n"
              "    exec /usr/bin/dylanos-configuration \"$@\"\n"
              "fi\n"
              "exec /usr/bin/systemsettings.kde \"$@\"\n",
              0o755)
    # `kcmshell6` es la puerta por la que seguía apareciendo una ventana de KDE:
    # cada botón que abre un módulo lanzaba este proceso aparte con su propio
    # marco de «Configuración del sistema». Se sustituye por un traductor que
    # convierte el módulo pedido en la página equivalente de DylanOS
    # Configuration. Los módulos sin equivalente declarado no abren nada de KDE:
    # avisan y salen, que es preferible a mostrar un panel ajeno.
    if (dest / "usr/bin/kcmshell6").exists() and not (dest / "usr/bin/kcmshell6.kde").exists():
        shutil.copy2(dest / "usr/bin/kcmshell6", dest / "usr/bin/kcmshell6.kde")
        (dest / "usr/bin/kcmshell6.kde").chmod(0o755)
    write("/usr/bin/kcmshell6",
          "#!/bin/sh\n"
          "# Traduce un módulo KCM a la página equivalente de DylanOS Configuration.\n"
          "# Nunca abre la ventana de Configuración del sistema de KDE.\n"
          "page=\n"
          "for arg in \"$@\"; do\n"
          "    case \"$arg\" in\n"
          "        kcm_fonts|kcm_colors|kcm_cursortheme|kcm_icons|kcm_desktoptheme|kcm_lookandfeel|kcm_style|kcm_splashscreen) page=personalization ;;\n"
          "        kcm_kwindecoration|kcm_kwin_effects|kcm_kwin_scripts|kcm_kwinrules|kcm_kwin_virtualdesktops|kcm_kwinxwayland|kcm_behavior|desktopbehavior|kcm_desktopbehavior) page=personalization ;;\n"
          "        kcm_users|kcm_sddm|kcm_login|kcm_smserver) page=accounts ;;\n"
          "        kcm_notifications) page=notifications ;;\n"
          "        kcm_bluetooth|kcm_gamecontroller|kcm_mouse|kcm_touchpad|kcm_touchscreen|kcm_tablet) page=bluetooth ;;\n"
          "        kcm_networkmanagement|kcm_proxy|kcm_ssl) page=network ;;\n"
          "        kcm_kscreen|kcm_nightlight|kcm_nightcolor) page=display ;;\n"
          "        kcm_pulseaudio|kcm_soundtheme) page=sound ;;\n"
          "        kcm_powerdevilprofilesconfig|kcm_powerdevilglobalconfig|kcm_energyinfo) page=power ;;\n"
          "        kcm_access|kcm_accessibility) page=accessibility ;;\n"
          "        kcm_regionandlang|kcm_locale|kcm_keyboard|kcm_keys) page=datetime ;;\n"
          "        kcm_baloofile|kcm_kded|kcm_autostart|kcm_activities) page=privacy ;;\n"
          "        *) page= ;;\n"
          "    esac\n"
          "    [ -n \"$page\" ] && break\n"
          "done\n"
          "if [ -z \"$page\" ]; then\n"
          "    echo 'Ese ajuste todavía no está integrado en DylanOS Configuration.' >&2\n"
          "    exit 1\n"
          "fi\n"
          "exec /usr/bin/dylanos-configuration --page \"$page\"\n",
          0o755)
    for key, name, icon, category in [
        ("notes", "Notas", "accessories-text-editor", "Utility;TextEditor"),
        ("dev", "Desarrollo DylanOS", "applications-development", "Development"),
        ("monitor", "Monitor DylanOS", "utilities-system-monitor", "System;Monitor"),
        ("store", "DylanOS Store", "dylanos-store", "Settings;PackageManager"),
    ]:
        if key == "store":
            write("/usr/share/applications/org.dylanos.store.desktop", f"[Desktop Entry]\nType=Application\nName={name}\nComment=Descubre e instala aplicaciones\nExec=dylanos-store\nStartupWMClass=dylanos-store\nIcon={icon}\nTerminal=false\nCategories={category};\nStartupNotify=true\n")
        else:
            write(f"/usr/share/applications/org.dylanos.{key}.desktop", f"[Desktop Entry]\nType=Application\nName={name}\nExec=dylanos --page {key}\nStartupWMClass=org.dylanos.{key}\nIcon={icon}\nTerminal=false\nCategories={category};\nStartupNotify=true\n")
    # La entrada "Archivos" del menú abre el gestor real, nunca una página del
    # workspace (el fallback anterior usaba "dylanos --page explorer", una
    # página que no existe y moría sin abrir nada). Se copia el .desktop
    # canónico del Explorer: el CMake del build vuelve a instalar el mismo
    # archivo después del staging (fallback idempotente).
    copy("apps/dylanos-explorer/assets/org.dylanos.explorer.desktop",
         "/usr/share/applications/org.dylanos.explorer.desktop")
    copy("apps/dylanos-process/org.dylanos.process.desktop",
         "/usr/share/applications/org.dylanos.process.desktop")
    write("/usr/bin/dylanos-console",
          "#!/bin/sh\n"
          "exec kitty --class org.dylanos.console --title \"DylanOS Console\" \"$@\"\n",
          0o755)
    write("/usr/bin/neofetch",
          "#!/bin/sh\n"
          "config=\"${XDG_CONFIG_HOME:-${HOME:-/root}/.config}/neofetch/config.conf\"\n"
          "[ -r \"$config\" ] || config=/etc/xdg/neofetch/config.conf\n"
          "exec /usr/bin/neowofetch --config \"$config\" \"$@\"\n",
          0o755)
    write("/usr/share/applications/org.dylanos.console.desktop",
          "[Desktop Entry]\nType=Application\nName=DylanOS Console\n"
          "GenericName=Terminal\nComment=Terminal oficial de DylanOS\n"
          "Exec=dylanos-console\nTryExec=kitty\nIcon=dylanos-console\n"
          "Terminal=false\nCategories=System;TerminalEmulator;\n"
          "StartupNotify=true\nStartupWMClass=org.dylanos.console\n"
          "Keywords=terminal;console;shell;kitty;\n")
    # DylanOS Configuration: única aplicación de configuración visible.
    # Fallback idempotente previo al build; CMake instala la canónica después.
    write("/usr/share/applications/org.dylanos.configuration.desktop",
          "[Desktop Entry]\nType=Application\nName=DylanOS Configuration\nGenericName=Configuración del sistema\n"
          "Comment=Configura DylanOS Crimson y KDE Plasma\nExec=dylanos-configuration\n"
          "StartupWMClass=org.dylanos.configuration\nIcon=dylanos-configuration\n"
          "Terminal=false\nCategories=Settings;\nStartupNotify=true\n")
    write("/etc/xdg/autostart/org.dylanos.crimson-glass.desktop",
          "[Desktop Entry]\nType=Application\nName=Crimson Glass\n"
          "Comment=Aplica la apariencia visual de DylanOS al iniciar sesión\n"
          "Exec=dylanos-configuration --apply-crimson-glass --headless\n"
          "OnlyShowIn=KDE;\nNoDisplay=true\nX-KDE-autostart-after=panel\n")
    # DylanOS Widgets: layout inicial solo en sistema instalado. El script
    # comprueba el medio live (/run/live/medium) y deja la sesión live sin
    # ningún widget; en disco aplica los tres widgets una única vez por
    # usuario. Se ejecuta después del panel para que plasmashell ya exista.
    write("/etc/xdg/autostart/org.dylanos.widgets.desktop",
          "[Desktop Entry]\nType=Application\nName=DylanOS Widgets\n"
          "Comment=Añade los widgets por defecto al escritorio instalado\n"
          "Exec=/usr/bin/python3 /usr/lib/dylanos/dylanos-widget-layout --apply\n"
          "OnlyShowIn=KDE;\nNoDisplay=true\nX-KDE-autostart-after=panel\n"
          "X-DylanOS-Installed-Only=true\n")
    write("/etc/xdg/plasma-workspace/env/dylanos-welcome-env.sh",
          "#!/bin/sh\n"
          "# Prepara el fondo de escritorio real para la bienvenida de KSplash.\n"
          "if [ -x /usr/lib/dylanos/dylanos-sync-welcome-wallpaper ]; then\n"
          "    /usr/lib/dylanos/dylanos-sync-welcome-wallpaper || true\n"
          "fi\n",
          0o755)
    write("/etc/xdg/autostart/org.dylanos.session-reveal.desktop",
          "[Desktop Entry]\nType=Application\nName=DylanOS Session Reveal\n"
          "Comment=Coordina la animación de revelación del escritorio al despertar la pantalla\n"
          "Exec=/usr/bin/dylanos-reveal-daemon\n"
          "TryExec=/usr/bin/dylanos-reveal-daemon\n"
          "OnlyShowIn=KDE;\nNoDisplay=true\nX-KDE-autostart-after=panel\n")
    # La galería (dylanos-widgets) es una app nativa instalada por CMake; su
    # .desktop canónico se conserva tal cual. Este write es solo el respaldo
    # idempotente previo al build, igual que el de Configuration.
    write("/usr/share/applications/org.dylanos.widgets.desktop",
          "[Desktop Entry]\nType=Application\nName=DylanOS Widgets\n"
          "GenericName=Galería de widgets\nComment=Galería de widgets del escritorio DylanOS\n"
          "Exec=dylanos-widgets\nTryExec=dylanos-widgets\nIcon=org.dylanos.widgets\n"
          "Terminal=false\nStartupNotify=true\nStartupWMClass=org.dylanos.widgets\n"
          "Categories=Utility;\n")
    # Iconos propios de la app (existen tras compilarla: los genera CMake y el
    # script de preparación de recursos; se instalan solo si están presentes).
    if (ROOT / "apps/dylanos-configuration/assets/dylanos-configuration.png").exists():
        copy("apps/dylanos-configuration/assets/dylanos-configuration.png",
             "/usr/share/icons/hicolor/512x512/apps/dylanos-configuration.png")
    if (ROOT / "apps/dylanos-configuration/assets/dylanos-configuration.svg").exists():
        copy("apps/dylanos-configuration/assets/dylanos-configuration.svg",
             "/usr/share/icons/hicolor/scalable/apps/dylanos-configuration.svg")
    # Una sola aplicación de configuración visible: se ocultan (NoDisplay) las
    # entradas de menú duplicadas SIN tocar binarios ni módulos KCM de KDE, que
    # DylanOS Configuration sigue usando como base funcional (kcmshell/KCM).
    def hide_duplicate(target):
        entry = dest / target.lstrip("/")
        if entry.exists():
            entry.write_text("[Desktop Entry]\nType=Application\nNoDisplay=true\n", encoding="utf-8")
    for duplicate in [
        "/usr/share/applications/org.kde.plasma-systemmonitor.desktop",
        "/usr/share/applications/plasma-systemmonitor.desktop",
        "/usr/share/plasma/kinfocenter/externalmodules/kcm_external_plasma-systemmonitor.desktop",
        "/usr/share/applications/systemsettings.desktop",
        "/usr/share/applications/kdesystemsettings.desktop",
        "/usr/share/applications/org.kde.plasma.settings.open.desktop",
        "/usr/share/applications/org.kde.kinfocenter.desktop",
        "/usr/share/applications/org.gnome.Settings.desktop",
        "/usr/share/applications/xfce-settings-manager.desktop",
        "/usr/share/applications/lightdm-settings.desktop",
        "/usr/share/applications/kitty.desktop",
        "/usr/share/applications/kitty-open.desktop",
        "/usr/share/applications/display-im7.q16.desktop",
        "/usr/share/applications/display-im6.q16.desktop",
        "/usr/share/applications/org.kde.kwalletmanager.desktop",
        "/usr/share/applications/org.kde.kwalletmanager5.desktop",
    ]:
        hide_duplicate(duplicate)
    # DylanOS Welcome (React nativo + núcleo Rust) sustituye a KDE Plasma Welcome
    # y al wrapper que abría `dylanos --page welcome`. El binario
    # /usr/bin/dylanos-welcome lo instala el CMake de apps/dylanos-welcome; aquí
    # solo se deja el lanzador canónico, el icono y el arranque de sesión.
    copy("apps/dylanos-welcome/org.dylanos.welcome.desktop",
         "/usr/share/applications/org.dylanos.welcome.desktop")
    copy("apps/dylanos-welcome/assets/icons/org.dylanos.welcome.svg",
         "/usr/share/icons/hicolor/scalable/apps/org.dylanos.welcome.svg")
    for size in (48, 64, 128, 256):
        copy(f"apps/dylanos-welcome/assets/icons/org.dylanos.welcome-{size}.png",
             f"/usr/share/icons/hicolor/{size}x{size}/apps/org.dylanos.welcome.png")
    # `--first-run` abre la ventana solo si el usuario aún no la vio (o pidió
    # verla en cada inicio); el estado lo lleva el núcleo Rust.
    write("/etc/xdg/autostart/org.dylanos.welcome.desktop",
          "[Desktop Entry]\nType=Application\nName=DylanOS Welcome\n"
          "Comment=Bienvenida de DylanOS en el primer inicio de sesión\n"
          "Exec=/usr/bin/dylanos-welcome --first-run\n"
          "TryExec=/usr/bin/dylanos-welcome\n"
          "Icon=org.dylanos.welcome\n"
          "OnlyShowIn=KDE;\nNoDisplay=true\nX-KDE-autostart-after=panel\n")
    # KDE Plasma Welcome se reemplaza por completo: ni lanzador ni autostart.
    remove("/usr/share/applications/org.kde.plasma-welcome.desktop")
    remove("/etc/xdg/autostart/org.kde.plasma-welcome.desktop")
    # El wrapper sh de builds anteriores (abría `dylanos --page welcome`) no debe
    # sobrevivir en un chroot reutilizado; el binario nativo no se toca.
    legacy_wrapper = dest / "usr/bin/dylanos-welcome"
    if legacy_wrapper.is_file() and b"--page welcome" in legacy_wrapper.read_bytes()[:400]:
        remove("/usr/bin/dylanos-welcome")
    write("/etc/sddm.conf.d/10-dylanos.conf", "[Theme]\nCurrent=DylanOS-Crimson\nCursorTheme=breeze_cursors\n\n[General]\nInputMethod=\n\n[Autologin]\nUser=dylan\nSession=plasmax11.desktop\nRelogin=false\n")
    # En el sistema instalado el GRUB no debe mostrar menú: arranca DylanOS
    # directamente. El menú del LIVE lo genera scripts/iso.sh (timeout=10).
    # DylanOS Explorer es el gestor de archivos predeterminado del sistema:
    # cualquier "Abrir carpeta" (navegador, GTK, Qt) lo abre él.
    # Firefox ESR es el navegador predeterminado del sistema.
    write("/usr/share/applications/mimeapps.list",
          "[Default Applications]\n"
          "text/html=firefox-esr.desktop;\n"
          "x-scheme-handler/http=firefox-esr.desktop;\n"
          "x-scheme-handler/https=firefox-esr.desktop;\n"
          "inode/directory=org.dylanos.explorer.desktop;\n"
          "x-directory/normal=org.dylanos.explorer.desktop;\n")
    write("/etc/default/grub.d/dylanos.cfg", 'GRUB_DISTRIBUTOR="DylanOS"\nGRUB_THEME="/usr/share/grub/themes/dylanos/theme.txt"\nGRUB_CMDLINE_LINUX_DEFAULT="quiet splash"\nGRUB_TIMEOUT=0\nGRUB_TIMEOUT_STYLE=hidden\n')
    write("/etc/sudoers.d/dylan", "dylan ALL=(ALL) NOPASSWD: ALL\n", 0o440)
    passwd_path = dest / "etc/passwd"
    if passwd_path.exists() and "dylan:" not in passwd_path.read_text(encoding="utf-8"):
        with passwd_path.open("a", encoding="utf-8") as f:
            f.write("dylan:x:1000:1000:DylanOS Live:/home/dylan:/bin/bash\n")
    shadow_path = dest / "etc/shadow"
    if not shadow_path.exists() or shadow_path.stat().st_size == 0:
        # El chroot debe traer /etc/shadow desde debootstrap. Si falta, PAM no
        # autentica a nadie y el ISO sólo entra por autologin: el fallo pasa
        # inadvertido hasta que se abre una consola o se bloquea la sesión.
        # Se genera uno mínimo con root bloqueado y el usuario live sin
        # contraseña, coherente con la entrada que se añade justo después.
        shadow_path.write_text("root:*:19700:0:99999:7:::\n", encoding="utf-8")
        os.chmod(shadow_path, 0o640)
    if "dylan:" not in shadow_path.read_text(encoding="utf-8"):
        with shadow_path.open("a", encoding="utf-8") as f:
            f.write("dylan::19700:0:99999:7:::\n")
    group_path = dest / "etc/group"
    if group_path.exists():
        grp_content = group_path.read_text(encoding="utf-8")
        if "dylan:" not in grp_content:
            grp_content += "dylan:x:1000:\n"
        for grp in ["sudo", "audio", "video", "render", "netdev", "plugdev", "input", "users"]:
            grp_content = re.sub(rf"(?m)^({grp}:x:\d+:)(.*)$", lambda m: f"{m.group(1)}{m.group(2) + ',' if m.group(2) and not m.group(2).endswith(',') else m.group(2)}dylan" if "dylan" not in m.group(2) else m.group(0), grp_content)
        group_path.write_text(grp_content, encoding="utf-8")
    home_dylan = dest / "home/dylan"
    # El home del live debe ser EXACTAMENTE el skel. Copiar encima
    # (dirs_exist_ok=True) arrastraría al ISO el estado de sesiones de QA
    # reales sobre el chroot (kwinrc con blur desactivado, appletsrc runtime
    # que anula el layout de paneles, caches, kwalletd, historial…), y el
    # usuario live arrancaría con la identidad visual rota.
    if home_dylan.is_symlink() or home_dylan.is_file():
        home_dylan.unlink()
    elif home_dylan.is_dir():
        shutil.rmtree(home_dylan)
    if (dest / "etc/skel").exists():
        shutil.copytree(dest / "etc/skel", home_dylan)
    else:
        home_dylan.mkdir(parents=True, exist_ok=True)
    if os.geteuid() == 0:
        for p in [home_dylan] + list(home_dylan.rglob("*")):
            try:
                # follow_symlinks=False: lchown; un symlink (válido o colgante)
                # no debe apropiar a su objetivo (p. ej. /etc/passwd).
                os.chown(p, 1000, 1000, follow_symlinks=False)
            except FileNotFoundError:
                # Entrada borrada durante el staging (p. ej. runtime de pulse
                # en un chroot reutilizado): nada que apropiar.
                pass
    xsessions_dir = dest / "usr/share/xsessions"
    if (xsessions_dir / "plasmax11.desktop").exists() and not (xsessions_dir / "plasma.desktop").exists():
        try:
            (xsessions_dir / "plasma.desktop").symlink_to("plasmax11.desktop")
        except FileExistsError:
            pass
    # En QEMU TCG (sin KVM) la primera carga de Qt sobre llvmpipe tarda varios
    # segundos por proceso. Los timeouts por defecto de los servicios de sesión
    # se agotan y systemd los mata, dejando la sesión a medias:
    #
    #   plasma-kglobalaccel.service: start operation timed out   (TimeoutSec=5)
    #   plasma-kwin_x11.service: start operation timed out        (default 90)
    #   plasma-plasmashell.service: start operation timed out     (TimeoutSec=40)
    #   xdg-desktop-portal.service: Failed with result 'timeout'
    #   ksmserver: Couldn't start kglobalaccel: ServiceUnknown
    #
    # Sin KWin no hay compositor y sin plasmashell no hay paneles ni fondo: el
    # usuario ve KSplash con el logo y los puntos grises (stage 0) y después
    # todo negro. Reproducido en la VM con el journal a la serial. Los drop-ins
    # solo amplían el margen; en hardware real el arranque sigue siendo rápido.
    session_units = (
        "plasma-kglobalaccel",
        "plasma-kwin_x11",
        "plasma-plasmashell",
        "plasma-ksmserver",
        "plasma-kcminit",
        "plasma-kactivitymanagerd",
        "xdg-desktop-portal",
    )
    for unit in session_units:
        write(
            f"/etc/systemd/user/{unit}.service.d/50-dylanos-vm-timeout.conf",
            "[Service]\n"
            "# TCG sin KVM: la primera carga de Qt puede exceder el timeout por\n"
            "# defecto y systemd mataría el servicio, rompiendo la sesión.\n"
            "TimeoutStartSec=300\n"
            "TimeoutSec=300\n"
            "RestartSec=2\n",
            0o644,
        )
    # KWin X11 puede caerse al inicializar OpenGL sobre la GPU virtual de QEMU.
    # NO se usa KWIN_COMPOSE=Q: en KWin 6.3 QPainter no es un compositor válido
    # en X11 (compositor_x11.cpp: "QPainter compositing is unsupported on X11")
    # y, si KWIN_COMPOSE está definido y no puede cumplirse, KWin ejecuta
    # qApp->quit(): sale silencioso, plasmashell no encuentra pantalla válida
    # ("Did not find a valid screen to place a new panel") y el escritorio queda
    # negro. En VM sin virgl se fuerza el renderizado software de Mesa
    # (llvmpipe), conservando el compositor OpenGL real y Crimson Glass; con
    # virgl o en hardware físico se usa el camino normal. KWIN_COMPOSE se limpia siempre para que un valor
    # heredado (builds reutilizados) no abandone la sesión. El wrapper se usa
    # también para el acceso directo de SDDM.
    #
    # El wrapper NO intenta arrancar kactivitymanagerd: en este punto
    # startplasma-x11 todavía no ha creado el bus de sesión, así que
    # DBUS_SESSION_BUS_ADDRESS no existe y cualquier dbus-send falla (solo
    # quema 30 s de espera inútil antes del splash). startplasma-x11 arranca
    # el bus y plasma-kactivitymanagerd.service se activa por DBus.
    write(
        "/usr/bin/dylanos-startplasma-x11",
        """#!/bin/sh
# Con virtio-gpu + OpenGL (virgl) Xorg acelera con glamor y KWin compone con
# la GPU virtual, así que Crimson Glass conserva el blur real. Solo sin esa
# aceleración se fuerza el render software de Mesa.
pantalla=${DISPLAY#*:}
pantalla=${pantalla%%.*}
if command -v systemd-detect-virt >/dev/null 2>&1 && systemd-detect-virt -q \
        && ! grep -qs 'glamor X acceleration enabled on virgl' "/var/log/Xorg.${pantalla:-0}.log"; then
    export LIBGL_ALWAYS_SOFTWARE=1
fi
unset KWIN_COMPOSE
exec /usr/bin/startplasma-x11 "$@"
""",
        0o755,
    )
    for session in (xsessions_dir / "plasmax11.desktop", xsessions_dir / "plasma.desktop"):
        if session.exists() and not session.is_symlink():
            session_text = session.read_text(encoding="utf-8")
            session_text = session_text.replace(
                "Exec=/usr/bin/startplasma-x11",
                "Exec=/usr/bin/dylanos-startplasma-x11",
            )
            session.write_text(session_text, encoding="utf-8")
    # Patch live-config's 0085-sddm to use plasmax11.desktop explicitly for
    # Plasma 6 on Trixie.  The default "plasma.desktop" resolves to the Wayland
    # session first, which fails on VMs without GPU acceleration (TCG).
    sddm_hook = dest / "lib/live/config/0085-sddm"
    if sddm_hook.exists():
        hook_text = sddm_hook.read_text(encoding="utf-8")
        hook_text = hook_text.replace(
            'LIVE_SESSION="plasma.desktop"',
            'LIVE_SESSION="plasmax11.desktop"',
        )
        sddm_hook.write_text(hook_text, encoding="utf-8")
    # SDDM override: explicitly conflict with plymouth-quit-wait and quit plymouth
    # so SDDM never hangs behind Plymouth on physical hardware or QEMU.
    write(
        "/etc/systemd/system/sddm.service.d/override.conf",
        "[Unit]\nConflicts=plymouth-quit-wait.service\nAfter=plymouth-start.service\nOnFailure=plymouth-quit.service\n\n[Service]\nExecStartPre=-/usr/bin/plymouth quit\n",
    )
    sddm_target_link = dest / "etc/systemd/system/graphical.target.wants/sddm.service"
    if not sddm_target_link.exists():
        sddm_target_link.parent.mkdir(parents=True, exist_ok=True)
        try:
            sddm_target_link.symlink_to("/lib/systemd/system/sddm.service")
        except FileExistsError:
            pass
    write("/etc/hostname", "dylanos\n")
    write("/etc/hosts", "127.0.0.1 localhost\n127.0.1.1 dylanos\n::1 localhost ip6-localhost ip6-loopback\n")
    version = (version or os.environ.get("DYLANOS_VERSION", "1.1.0-pre-beta")).strip()
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+(?:[-+][A-Za-z0-9.-]+)?|1\.0-beta", version):
        raise ValueError(f"Versión DylanOS inválida: {version!r}")
    version_label = version
    version_id = version.split("+", 1)[0]
    write("/etc/dylanos-release", f"DylanOS {version_label}\nBase: Debian 13 (trixie)\n")
    write("/usr/lib/os-release", f'PRETTY_NAME="DylanOS {version_label}"\nNAME="DylanOS"\nID=dylanos\nID_LIKE=debian\nVERSION_ID="{version_id}"\nVERSION="{version_label} (trixie)"\nVERSION_CODENAME=trixie\nHOME_URL="https://github.com/dylanneymarmontalvo2014-lgtm/DylanOS"\n')
    # DylanOS usa su instalador propio (installer/dylanos-installer);
    # Calamares ya no forma parte de la imagen.
    write("/etc/initramfs-tools/conf.d/dylanos-permissions", "UMASK=0077\n")
    write("/etc/dpkg/origins/dylanos", "Vendor: DylanOS\nVendor-URL: https://github.com/dylanneymarmontalvo2014-lgtm/DylanOS\nParent: Debian\n")

    # Saneado final del payload DylanOS. `copy()` ya normaliza lo que instala en
    # esta pasada, pero un chroot reutilizado (`build.sh --resume`) puede
    # conservar archivos de un build anterior con modo 0600 —así llegó al ISO un
    # main.qml del dock ilegible y Plasma descartó el applet—. Solo se tocan los
    # árboles que pertenecen a DylanOS: los permisos sensibles del sistema
    # (/etc/shadow, /etc/sudoers, claves) quedan intactos.
    for tree in (
        "usr/share/plasma/plasmoids",
        "usr/share/plasma/look-and-feel",
        "usr/share/kwin/effects",
        "usr/share/aurorae/themes",
        "usr/share/sddm/themes",
        "usr/share/wallpapers",
        "usr/share/dylanos",
        "usr/share/dylanos-app-center",
        "usr/lib/dylanos",
        "usr/share/icons/DylanIcons-Crimson",
    ):
        base = dest / tree
        if not base.is_dir():
            continue
        for dirpath, dirnames, filenames in os.walk(base):
            here = Path(dirpath)
            here.chmod(0o755)
            for name in dirnames:
                (here / name).chmod(0o755)
            for name in filenames:
                entry = here / name
                if entry.is_symlink():
                    continue
                entry.chmod(0o755 if entry.stat().st_mode & 0o111 else 0o644)
    print(f"Payload DylanOS instalado en {dest}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("destination")
    parser.add_argument("--installer-dist", type=Path)
    parser.add_argument("--version")
    args = parser.parse_args()
    stage(args.destination, args.installer_dist, args.version)
