"""Check that the installed payload is complete and safe to regenerate."""
import importlib.util
import json
import os
import subprocess
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("stage", ROOT / "scripts/stage.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class StagingTest(unittest.TestCase):
    def test_browser_defaults_preserve_existing_user_preferences(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            user_mimeapps = root / "home/alice/.config/mimeapps.list"
            user_mimeapps.parent.mkdir(parents=True)
            original = (
                b"[Default Applications]\n"
                b"text/html=custom-browser.desktop;\n"
                b"x-scheme-handler/http=custom-browser.desktop;\n"
            )
            user_mimeapps.write_bytes(original)

            module.stage(root)

            self.assertEqual(user_mimeapps.read_bytes(), original)
            # El navegador oficial es obligatorio: el staging instala siempre su
            # lanzador e icono, y el binario se valida en el build de release.
            self.assertTrue(
                (root / "usr/share/applications/org.dylanos.browser.desktop").is_file()
            )
            self.assertTrue(
                (root / "usr/share/icons/hicolor/scalable/apps/dylanos-browser.svg").is_file()
            )
            self.assertFalse(
                (root / "usr/share/applications/firefox-esr.desktop").exists()
            )
            for relative in (
                "etc/skel/.config/mimeapps.list",
                "usr/share/applications/mimeapps.list",
            ):
                mimeapps = (root / relative).read_text(encoding="utf-8")
                self.assertIn(
                    "text/html=org.dylanos.browser.desktop;", mimeapps
                )
                self.assertIn(
                    "x-scheme-handler/http=org.dylanos.browser.desktop;", mimeapps
                )
                self.assertIn(
                    "x-scheme-handler/https=org.dylanos.browser.desktop;", mimeapps
                )
                self.assertNotIn("firefox-esr.desktop", mimeapps)

    def test_about_command_uses_the_maintainers_file(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            module.stage(root)
            about = root / "usr/bin/about"
            self.assertTrue(about.stat().st_mode & 0o111)
            credits = root / "usr/share/dylanos/MAINTAINERS.txt"
            env = {**__import__("os").environ, "DYLANOS_MAINTAINERS_FILE": str(credits)}
            result = __import__("subprocess").run(
                ["python3", str(about)], text=True, capture_output=True, check=False, env=env,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout, "Gracias a Dylan y Cristopher Borjas, podemos mantener este bonito sistema.\n")
            credits.write_text(credits.read_text(encoding="utf-8") + "\nMANTENEDOR\n----------\nAda Lovelace\n", encoding="utf-8")
            result = __import__("subprocess").run(
                ["python3", str(about)], text=True, capture_output=True, check=False, env=env,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout, "Gracias a Dylan, Cristopher Borjas y Ada Lovelace, podemos mantener este bonito sistema.\n")

    def test_refuses_host_and_repository(self):
        for path in ("/", ROOT, ROOT.parent):
            with self.assertRaises(ValueError): module.stage(path)

    def test_release_version_is_reflected_in_system_metadata(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            module.stage(root, version="2.4.1")
            release = (root / "etc/dylanos-release").read_text(encoding="utf-8")
            os_release = (root / "usr/lib/os-release").read_text(encoding="utf-8")
            self.assertIn("DylanOS 2.4.1", release)
            self.assertIn('PRETTY_NAME="DylanOS 2.4.1"', os_release)
            self.assertIn('VERSION_ID="2.4.1"', os_release)

    def test_stage_rejects_unsafe_release_version(self):
        with tempfile.TemporaryDirectory() as folder:
            with self.assertRaises(ValueError):
                module.stage(Path(folder) / "root", version="../../evil")

    def test_payload_and_repeat_staging(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            applications = root / "usr/share/applications"
            applications.mkdir(parents=True)
            for filename in ("org.kde.plasma-systemmonitor.desktop", "plasma-systemmonitor.desktop"):
                (applications / filename).write_text("[Desktop Entry]\nName=Plasma System Monitor\n")
            module.stage(root)
            self.assertTrue((root / "usr/share/applications/org.dylanos.process.desktop").is_file())
            self.assertTrue((root / "usr/share/icons/hicolor/scalable/apps/dylanos-process.svg").is_file())
            process_icon = (root / "usr/share/icons/hicolor/scalable/apps/dylanos-process.svg").read_text(encoding="utf-8")
            self.assertIn('<title id="title">DylanOS Process</title>', process_icon)
            self.assertIn("#DC143C", process_icon)
            self.assertIn("#0A0A0A", process_icon)
            for filename in ("org.kde.plasma-systemmonitor.desktop", "plasma-systemmonitor.desktop"):
                self.assertFalse((applications / filename).exists(), f"No debe quedar el lanzador upstream {filename}")
            self.assertFalse((root / "usr/bin/plasma-systemmonitor").exists())
            process_desktop = (root / "usr/share/applications/org.dylanos.process.desktop").read_text(encoding="utf-8")
            self.assertIn("Exec=dylanos-process", process_desktop)
            self.assertIn("Icon=dylanos-process", process_desktop)
            self.assertTrue((root / "usr/share/metainfo/org.dylanos.process.metainfo.xml").is_file())
            paths = ["usr/bin/dylanos", "usr/bin/dylanos-spotlight", "usr/bin/dylanos-installer",
                     "usr/share/dylanos/workspace/qml/Main.qml",
                     "usr/share/dylanos/installer/backend/server.py",
                     "usr/share/dylanos/installer/native/main.py",
                     "usr/share/dylanos/spotlight/qml/Main.qml",
                     "usr/share/dylanos/branding/logo.png",
                     "usr/share/icons/hicolor/512x512/apps/distributor-logo-dylanos.png",
                     "usr/share/aurorae/themes/DylanOS-Crimson/DylanOS-Crimsonrc",
                     "usr/share/aurorae/themes/DylanOS-Crimson-Light/DylanOS-Crimson-Lightrc",
                     "usr/share/aurorae/themes/DylanOS-Crimson-Glass/decoration.svg",
                     "usr/share/aurorae/themes/shared/close.svg",
                     "etc/skel/.config/kwinrc",
                     "usr/share/wallpapers/DylanOS/DylanOS-Dark.png",
                     "usr/bin/dylanos-theme-wallpaper",
                     "usr/share/wallpapers/DylanOS/dylanos-default.png",
                     "usr/share/plasma/look-and-feel/org.dylanos.crimson/contents/splash/Splash.qml",
                     "usr/share/plasma/plasmoids/com.dylanos.activeapp/contents/ui/main.qml",
                     "usr/share/plasma/plasmoids/com.dylanos.activeapp/contents/ui/ActiveAppLogic.js",
                     "usr/share/dylanos/workspace/assets/logo.png",
                     "etc/skel/.config/ksplashrc",
                     "etc/skel/.config/kitty/kitty.conf",
                     "etc/xdg/kitty/kitty.conf",
                     "etc/skel/.config/neofetch/config.conf",
                     "etc/xdg/neofetch/config.conf",
                     "usr/bin/dylanos-console",
                     "usr/bin/neofetch",
                     "usr/share/applications/org.dylanos.console.desktop",
                     "usr/share/dylanos/shell/dylanos-ghost.sh",
                     "usr/share/dylanos/shell/dylanos-ozi.sh",
                     "usr/lib/dylanos/ozi-flappy.py",
                     "usr/share/icons/hicolor/scalable/apps/dylanos-console.svg",
                     "etc/skel/.bashrc",
                     "usr/share/applications/dylanos-installer.desktop",
                     "etc/skel/Desktop/instalar-dylanos.desktop",
                     "etc/skel/Escritorio/instalar-dylanos.desktop",
                     "usr/share/wallpapers/DylanOS/DylanOS-Light.png",
                     "usr/share/sddm/themes/DylanOS-Crimson/Main.qml",
                     "usr/share/grub/themes/dylanos/theme.txt",
                     "usr/share/plymouth/themes/dylanos/dylanos.script",
                     "usr/share/plasma/look-and-feel/org.dylanos.crimson/contents/layouts/org.kde.plasma.desktop-layout.js",
                     "usr/share/plasma/desktoptheme/DylanOS-Crimson/translucent/widgets/panel-background.svg",
                     "usr/share/plasma/desktoptheme/DylanOS-Crimson/translucent/dialogs/background.svg",
                     "usr/share/themes/DylanOS-Crimson/gtk-3.0/gtk.css",
                     "usr/share/themes/DylanOS-Crimson/gtk-4.0/gtk.css",
                     "usr/share/themes/DylanOS-Crimson/index.theme",
                     "etc/skel/.config/gtk-3.0/settings.ini",
                     "etc/skel/.config/gtk-4.0/settings.ini"]
            for path in paths: self.assertTrue((root / path).is_file(), path)
            # Crimson-glass es el acabado predeterminado del ISO: un usuario
            # nuevo arranca con el marco translúcido y los efectos cargados.
            kwinrc = (root / "etc/skel/.config/kwinrc").read_text()
            self.assertIn("__aurorae__svg__DylanOS-Crimson-Glass", kwinrc)
            self.assertIn("translucencyEnabled=true", kwinrc)
            self.assertIn("[Effect-blur]", kwinrc)
            self.assertIn("BlurStrength=7", kwinrc)
            self.assertIn("slideEnabled=false", kwinrc)
            baloorc = root / "etc/skel/.config/baloofilerc"
            self.assertTrue(baloorc.is_file())
            self.assertIn("Indexing-Enabled=false", baloorc.read_text(encoding="utf-8"))
            source_dist = ROOT / "installer/dylanos-installer/dist"
            staged_dist = root / "usr/share/dylanos/installer/dist/index.html"
            if source_dist.is_dir():
                self.assertTrue(staged_dist.is_file())
            else:
                self.assertFalse(staged_dist.exists(), "El staging sin build no debe inventar el frontend")
            # Calamares quedó eliminado: sin branding ni lanzadores de terceros.
            self.assertFalse((root / "etc/calamares").exists())
            self.assertFalse((root / "usr/share/applications/calamares-install-debian.desktop").exists())
            # El instalador nativo abre su propia ventana de escritorio (Qt
            # WebEngine): nunca se lanza Firefox ni un navegador externo.
            installer = (root / "usr/bin/dylanos-installer").read_text()
            self.assertIn("installer/native/main.py", installer)
            self.assertNotIn("firefox", installer.lower())
            self.assertNotIn("xdg-open", installer)
            self.assertNotIn('-P "DylanOSInstaller"', installer)
            native = (root / "usr/share/dylanos/installer/native/main.py").read_text()
            self.assertIn("QWebEngineView", native)
            self.assertIn("launch_backend", native)
            desktop = (root / "usr/share/applications/dylanos-installer.desktop").read_text()
            self.assertIn("Exec=/usr/bin/dylanos-installer", desktop)
            self.assertIn("StartupWMClass=dylanos-installer", desktop)
            # El instalador debe aparecer como icono de escritorio en la sesión live:
            # el archivo de escritorio en skel/Desktop/ con permisos de ejecución
            # hace que Plasma lo trate como lanzador de confianza (doble clic directo).
            desktop_shortcut_path = root / "etc/skel/Desktop/instalar-dylanos.desktop"
            self.assertTrue(desktop_shortcut_path.is_file(),
                            "Falta el acceso directo del instalador en el escritorio live")
            desktop_shortcut = desktop_shortcut_path.read_text()
            self.assertIn("Exec=/usr/bin/dylanos-installer", desktop_shortcut)
            self.assertIn("Icon=distributor-logo-dylanos", desktop_shortcut)
            self.assertIn("StartupWMClass=dylanos-installer", desktop_shortcut)
            # Permisos 0o755: Plasma solo muestra el icono sin diálogo si el
            # archivo es ejecutable.
            mode = desktop_shortcut_path.stat().st_mode & 0o777
            self.assertEqual(mode, 0o755,
                             f"El acceso directo del instalador debe ser 0o755, tiene {oct(mode)}")
            # El escritorio se traduce según el locale (xdg-user-dirs), así que
            # el lanzador debe existir también en ~/Escritorio para el live es_ES.
            localized_shortcut = root / "etc/skel/Escritorio/instalar-dylanos.desktop"
            self.assertTrue(localized_shortcut.is_file(),
                            "Falta el acceso directo del instalador en ~/Escritorio")
            self.assertEqual(localized_shortcut.read_text(), desktop_shortcut_path.read_text())
            # La sesión live es un escritorio de vista previa: el instalador NO
            # debe autoejecutarse al iniciar sesión (nada de /etc/xdg/autostart).
            self.assertFalse((root / "etc/xdg/autostart/dylanos-installer.desktop").exists(),
                             "El instalador no debe autoejecutarse en la sesión live")
            # El nombre de la app mantiene su ancho natural para que los dos
            # separadores puedan centrar la fecha y la hora.
            activeapp = (root / "usr/share/plasma/plasmoids/com.dylanos.activeapp/contents/ui/main.qml").read_text()
            self.assertIn("Layout.fillWidth: false", activeapp)
            self.assertNotIn("maxTitleWidth", activeapp)
            # DylanOS Shell: búsqueda (Spotlight) y Centro de Control en la
            # barra superior, papelera al final del dock, reloj 12h con fecha.
            self.assertTrue((root / "usr/share/plasma/plasmoids/com.dylanos.search/metadata.json").is_file())
            self.assertTrue((root / "usr/share/plasma/plasmoids/com.dylanos.search/contents/ui/main.qml").is_file())
            dashboard = root / "usr/share/plasma/plasmoids/com.dylanos.dashboard"
            self.assertFalse(dashboard.exists(), "DylanOS no debe enviar widgets sobre el escritorio")
            self.assertTrue((root / "usr/share/plasma/plasmoids/com.dylanos.controlcenter/metadata.json").is_file())
            cc_root = root / "usr/share/plasma/plasmoids/com.dylanos.controlcenter"
            cc_main = (cc_root / "contents/ui/main.qml").read_text()
            self.assertIn("compactRepresentation", cc_main)
            self.assertIn("notificationModel: notifModel", cc_main)
            self.assertIn("SystemStatus.setMonitoringActive(root.expanded)", cc_main)
            status_qml = (cc_root / "contents/ui/SystemStatus.qml").read_text()
            self.assertIn("function toggleMute()", status_qml)
            self.assertIn("function setMicrophoneVolume(normalizedValue)", status_qml)
            self.assertIn("function toggleMicrophoneMute()", status_qml)
            self.assertIn("pactl get-source-volume @DEFAULT_SOURCE@", status_qml)
            self.assertIn("pactl set-source-volume @DEFAULT_SOURCE@", status_qml)
            self.assertIn("pactl set-source-mute @DEFAULT_SOURCE@ toggle", status_qml)
            self.assertIn("active: root.expanded", cc_main)
            cc_panel = (cc_root / "contents/ui/ControlCenterPanel.qml").read_text()
            self.assertIn("layer.enabled: root.active && root.visible", cc_panel)
            self.assertIn("onActiveChanged: if (active)", cc_panel)
            self.assertNotIn("Component.onCompleted: { MockData.refreshGaming(); MockData.refreshIoT() }", cc_panel)
            self.assertIn('Accessible.name: "Nivel del micrófono"', cc_panel)
            self.assertIn('"Micrófono no detectado"', cc_panel)
            self.assertIn("DylanOSDark", status_qml)
            self.assertIn("interval: 15000", status_qml)
            self.assertIn("running: root.monitoringActive", status_qml)
            self.assertIn("function setMonitoringActive(active)", status_qml)
            notifications_qml = (cc_root / "contents/ui/NotificationsPanel.qml").read_text()
            self.assertIn("model: root.notificationModel", notifications_qml)
            self.assertNotIn("NotificationManager.Notifications", notifications_qml)
            cc_meta = json.loads((cc_root / "metadata.json").read_text())
            self.assertEqual(cc_meta["KPlugin"]["Version"], "0.4.0")
            shell_layout = (root / "usr/share/plasma/look-and-feel/org.dylanos.crimson/contents/layouts/org.kde.plasma.desktop-layout.js").read_text()
            self.assertIn("org.kde.plasma.kicker", shell_layout)
            self.assertNotIn("com.dylanos.dashboard", shell_layout)
            self.assertIn("com.dylanos.controlcenter", shell_layout)
            self.assertIn("org.kde.plasma.trash", shell_layout)
            # La barra superior centra la fecha y la hora en un único panel.
            self.assertIn("com.dylanos.topclock", shell_layout)
            self.assertNotIn('addWidget("com.dylanos.isla")', shell_layout)
            self.assertIn("com.dylanos.desktop-shortcuts", shell_layout)
            for applet in ("com.dylanos.topclock", "com.dylanos.desktop-shortcuts"):
                staged = root / "usr/share/plasma/plasmoids" / applet
                self.assertTrue((staged / "metadata.json").is_file(), applet)
                self.assertTrue((staged / "contents/ui/main.qml").is_file(), applet)
            # SDDM replica el dashboard de referencia con identidad local real.
            sddm_main = (root / "usr/share/sddm/themes/DylanOS-Crimson/Main.qml").read_text()
            self.assertIn("sddm.login(", sddm_main)
            self.assertIn("userAvatarSource", sddm_main)
            self.assertIn("focus: true", sddm_main)
            for component in ("AccountCard", "SessionCard", "LocalTimeCard", "PowerCard"):
                self.assertIn(f"{component} {{}}", sddm_main)
                self.assertTrue((root / f"usr/share/sddm/themes/DylanOS-Crimson/components/{component}.qml").is_file())
            self.assertNotIn("fingerprint.svg", sddm_main)
            self.assertNotIn("WeatherCard", sddm_main)
            self.assertNotIn("CalendarCard", sddm_main)
            self.assertNotIn("MediaCard", sddm_main)
            self.assertNotIn("RemindersCard", sddm_main)
            self.assertNotIn("ShortcutsCard", sddm_main)
            self.assertNotIn("Battery", sddm_main)
            self.assertNotIn("Storage", sddm_main)
            self.assertNotIn("Network", sddm_main)
            power_card = (root / "usr/share/sddm/themes/DylanOS-Crimson/components/PowerCard.qml").read_text()
            for capability in ("sddm.canPowerOff", "sddm.canReboot", "sddm.canSuspend"):
                self.assertIn(capability, power_card)
            self.assertIn("background=/usr/share/wallpapers/DylanOS/dylanos-default.png",
                          (root / "usr/share/sddm/themes/DylanOS-Crimson/theme.conf").read_text())
            self.assertTrue((root / "usr/share/sddm/themes/DylanOS-Crimson/logo.png").is_file())
            # Las rutas locales de logo provienen de enlaces en el checkout y se materializan durante staging.
            for logo_path in (
                "usr/share/dylanos/workspace/assets/logo.png",
                "usr/share/plasma/plasmoids/com.dylanos.controlcenter/contents/ui/logo.png",
                "usr/share/plasma/look-and-feel/org.dylanos.crimson/contents/splash/images/logo.png",
                "usr/share/sddm/themes/DylanOS-Crimson/logo.png",
                "usr/share/plymouth/themes/dylanos/logo.png",
            ):
                self.assertEqual((root / logo_path).read_bytes(), (ROOT / "branding/logo.png").read_bytes(), logo_path)
            # En el sistema instalado el GRUB arranca DylanOS sin menú; el
            # menú visible solo existe en el LIVE (scripts/iso.sh, timeout=3).
            grubcfg = (root / "etc/default/grub.d/dylanos.cfg").read_text()
            self.assertIn("GRUB_TIMEOUT=0", grubcfg)
            self.assertIn("GRUB_TIMEOUT_STYLE=hidden", grubcfg)
            # La ventana del instalador abre con los botones de menú nativos
            # (minimizar/maximizar/cerrar); la pantalla completa es opcional.
            installer_native = (root / "usr/share/dylanos/installer/native/main.py").read_text()
            self.assertIn('"--fullscreen"', installer_native)
            self.assertIn("if args.fullscreen:", installer_native)
            self.assertIn("button[title=", installer_native)

            backend = (root / "usr/share/dylanos/installer/backend/server.py").read_text()
            self.assertIn("perform_installation", backend)
            self.assertIn("/api/install", backend)
            self.assertNotIn("firefox", backend.lower())

            # Terminal DylanOS: Kitty translúcido + neofetch con logo PNG.
            kitty = (root / "etc/skel/.config/kitty/kitty.conf").read_text()
            self.assertIn("background_opacity 0.50", kitty)
            self.assertIn("background_blur 24", kitty)
            self.assertIn("tab_bar_style separator", kitty)
            self.assertIn("scrollback_lines 50000", kitty)
            self.assertIn("#DC143C", kitty)
            console = (root / "usr/share/applications/org.dylanos.console.desktop").read_text()
            self.assertIn("Name=DylanOS Console", console)
            self.assertIn("Exec=dylanos-console", console)
            self.assertIn("StartupWMClass=org.dylanos.console", console)
            self.assertIn("org.dylanos.console",
                          (root / "usr/bin/dylanos-console").read_text())
            bashrc = (root / "etc/skel/.bashrc").read_text()
            self.assertIn("command_not_found_handle", bashrc)
            self.assertIn("PROMPT_COMMAND", bashrc)
            self.assertIn("dylanos-ghost.sh", bashrc)
            self.assertIn("neofetch", bashrc)
            self.assertNotIn("fastfetch", bashrc)
            neofetch = (root / "etc/skel/.config/neofetch/config.conf").read_text()
            self.assertIn('image_backend="kitty"', neofetch)
            self.assertIn("/usr/share/dylanos/neofetch/logo.png", neofetch)
            self.assertIn("DylanOS · Resumen del sistema", neofetch)
            self.assertIn("echo \"ozi ozi\"", (root / "etc/skel/.bashrc").read_text(encoding="utf-8"))
            self.assertIn("command python3 /usr/lib/dylanos/ozi-flappy.py",
                          (root / "usr/share/dylanos/shell/dylanos-ozi.sh").read_text(encoding="utf-8"))
            game = root / "usr/lib/dylanos/ozi-flappy.py"
            result = subprocess.run(["python3", str(game), "--self-test"], text=True,
                                    capture_output=True, check=False)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout.strip(), "Ozi Ozi Flappy: pruebas de estado OK")
            self.assertEqual((root / "usr/share/dylanos/neofetch/logo.png").read_bytes(),
                             (ROOT / "branding/logo.png").read_bytes())
            neofetch_wrapper = (root / "usr/bin/neofetch").read_text()
            self.assertIn("XDG_CONFIG_HOME", neofetch_wrapper)
            self.assertIn("/etc/xdg/neofetch/config.conf", neofetch_wrapper)
            self.assertIn('exec /usr/bin/neowofetch --config "$config"', neofetch_wrapper)
            self.assertFalse((root / "etc/skel/.config/konsolerc").exists())
            self.assertFalse((root / "usr/share/dylanos/fastfetch/logo.txt").exists())
            ghost = (root / "usr/share/dylanos/shell/dylanos-ghost.sh").read_text()
            self.assertIn("__dylanos_tab", ghost)
            self.assertIn(r'"\t"', ghost)
            kdeglobals = (root / "etc/skel/.config/kdeglobals").read_text()
            self.assertIn("TerminalApplication=dylanos-console", kdeglobals)
            self.assertIn("TerminalService=org.dylanos.console.desktop", kdeglobals)
            self.assertIn("Theme=DylanIcons-Crimson", kdeglobals)
            self.assertTrue((root / "usr/share/icons/DylanIcons-Crimson/index.theme").is_file())
            # El layout del panel nunca debe incluir el cambiador de escritorios.
            layout = (root / "usr/share/plasma/look-and-feel/org.dylanos.crimson/contents/layouts/org.kde.plasma.desktop-layout.js").read_text()
            self.assertNotIn('addWidget("org.kde.plasma.pager")', layout)
            self.assertIn('dock.addWidget("com.dylanos.dock")', layout)
            self.assertNotIn('dock.addWidget("org.kde.plasma.trash")', layout)
            staged_dock = root / "usr/share/plasma/plasmoids/com.dylanos.dock"
            self.assertTrue((staged_dock / "metadata.json").is_file())
            self.assertTrue((staged_dock / "contents/ui/DockTrashItem.qml").is_file())
            dock_meta = json.loads((staged_dock / "metadata.json").read_text())
            self.assertEqual(dock_meta["KPlugin"]["Version"], "0.6")
            self.assertIn("Crimson Glass", dock_meta["KPlugin"]["Description"])
            dock_main = (staged_dock / "contents/ui/main.qml").read_text()
            self.assertIn("DockTrack {", dock_main)
            self.assertIn("DockSurface {", dock_main)
            track = (staged_dock / "contents/ui/DockTrack.qml").read_text()
            self.assertIn("HoverHandler {", track)
            dock_icon = (staged_dock / "contents/ui/DockIcon.qml").read_text()
            self.assertIn("transformOrigin: Item.Bottom", dock_icon)
            for gtk_version in ("gtk-3.0", "gtk-4.0"):
                settings_ini = (root / "etc/skel/.config" / gtk_version / "settings.ini").read_text()
                self.assertIn("gtk-theme-name=DylanOS-Crimson", settings_ini)
                self.assertIn("gtk-application-prefer-dark-theme=1", settings_ini)
            self.assertEqual((root / "usr/share/wallpapers/DylanOS/dylanos-default.png").read_bytes(),
                             (ROOT / "branding/wallpapers/dylanos-default.png").read_bytes())
            for key in ("monitor", "dev", "notes"):
                launcher = (root / f"usr/share/applications/org.dylanos.{key}.desktop").read_text()
                self.assertIn(f"StartupWMClass=org.dylanos.{key}", launcher)
            # La tienda es la app nativa dylanos-store (fork de Discover),
            # ya no una página del workspace que lance plasma-discover.
            store = (root / "usr/share/applications/org.dylanos.store.desktop").read_text()
            self.assertIn("Exec=dylanos-store", store)
            self.assertIn("StartupWMClass=dylanos-store", store)
            self.assertIn("Icon=dylanos-store", store)
            self.assertNotIn("plasma-discover", store)
            # "Archivos" del menú es DylanOS Explorer (binario real), no una
            # página del workspace: la entrada staged es la canónica de la app.
            explorer = (root / "usr/share/applications/org.dylanos.explorer.desktop").read_text()
            self.assertIn("Exec=dylanos-explorer %U", explorer)
            self.assertIn("StartupWMClass=dylanos-explorer", explorer)
            self.assertNotIn("dylanos --page", explorer)
            # Las carpetas se abren con el Explorer: dolphin no se envía.
            mimeapps = (root / "etc/skel/.config/mimeapps.list").read_text()
            self.assertIn("inode/directory=org.dylanos.explorer.desktop;", mimeapps)
            self.assertIn("x-scheme-handler/terminal=org.dylanos.console.desktop;", mimeapps)
            # XDG solo lee mimeapps.list; mimeapps.info no aplica asociaciones
            # predeterminadas del sistema.
            system_mimeapps = (root / "usr/share/applications/mimeapps.list").read_text()
            self.assertIn("inode/directory=org.dylanos.explorer.desktop;", system_mimeapps)
            self.assertFalse((root / "usr/share/applications/mimeapps.info").exists())
            self.assertNotIn("dolphin", mimeapps)
            self.assertNotIn("konsole", mimeapps)
            # Re-staging sobre un root existente: debe limpiar artefactos
            # obsoletos (autostart del instalador y restos de Discover) sin
            # sobrescribir la configuración existente del usuario.
            stale_autostart = root / "etc/xdg/autostart/dylanos-installer.desktop"
            stale_autostart.parent.mkdir(parents=True, exist_ok=True)
            stale_autostart.write_text("[Desktop Entry]\nType=Application\n")
            stale_discover = root / "usr/share/applications/org.kde.discover.desktop"
            stale_discover.write_text("[Desktop Entry]\nType=Application\n")
            stale_files = root / "usr/share/applications/org.dylanos.files.desktop"
            stale_files.write_text("[Desktop Entry]\nType=Application\nName=Archivos\nExec=dylanos --page files\n")
            stale_konsole = root / "usr/share/applications/org.kde.konsole.desktop"
            stale_konsole.write_text("[Desktop Entry]\nType=Application\nName=Konsole\n")
            stale_konsolerc = root / "etc/skel/.config/konsolerc"
            stale_konsolerc.write_text("[Desktop Entry]\nDefaultProfile=DylanOS.profile\n")
            stale_kitty = root / "usr/share/applications/kitty.desktop"
            stale_kitty.write_text("[Desktop Entry]\nType=Application\nName=kitty\n")
            stale_im = root / "usr/share/applications/display-im7.q16.desktop"
            stale_im.write_text("[Desktop Entry]\nType=Application\nName=ImageMagick\n")
            stale_kwallet = root / "usr/share/applications/org.kde.kwalletmanager.desktop"
            stale_kwallet.write_text("[Desktop Entry]\nType=Application\nName=KWalletManager\n")
            stale_kwalletrc = root / "etc/skel/.config/kwalletrc"
            stale_kwalletrc.write_text("[Wallet]\nEnabled=false\n")
            stale_notifier = root / "etc/xdg/autostart/org.kde.discover.notifier.desktop"
            stale_notifier.parent.mkdir(parents=True, exist_ok=True)
            stale_notifier.write_text("[Desktop Entry]\nType=Application\n")
            stale_dashboard = root / "usr/share/plasma/plasmoids/com.dylanos.dashboard"
            stale_dashboard.mkdir(parents=True, exist_ok=True)
            (stale_dashboard / "metadata.json").write_text("{}\n")
            upstream_monitor = root / "usr/share/applications/org.kde.plasma-systemmonitor.desktop"
            upstream_monitor.parent.mkdir(parents=True, exist_ok=True)
            upstream_monitor.write_text("[Desktop Entry]\nType=Application\nExec=plasma-systemmonitor\n")
            alternate_monitor = root / "usr/share/applications/plasma-systemmonitor.desktop"
            alternate_monitor.write_text("[Desktop Entry]\nType=Application\nExec=plasma-systemmonitor\n")
            upstream_binary = root / "usr/bin/plasma-systemmonitor"
            upstream_binary.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
            upstream_metainfo = root / "usr/share/metainfo/org.kde.plasma-systemmonitor.metainfo.xml"
            upstream_metainfo.parent.mkdir(parents=True, exist_ok=True)
            upstream_metainfo.write_text("<component/>\n")
            original = (root / "etc/skel/.config/kdeglobals").read_text()
            module.stage(root)
            self.assertFalse(stale_autostart.exists(),
                             "stage() debe borrar el autostart obsoleto del instalador")
            self.assertFalse(stale_discover.exists(),
                             "stage() debe borrar los restos de plasma-discover")
            self.assertFalse(stale_notifier.exists(),
                             "stage() debe borrar el autostart obsoleto del notifier de Discover")
            self.assertFalse(stale_dashboard.exists(),
                             "stage() debe borrar el dashboard de chroots reutilizados")
            self.assertFalse(upstream_monitor.exists(),
                             "stage() debe ocultar el lanzador upstream sin borrarlo")
            alternate_monitor = root / "usr/share/applications/plasma-systemmonitor.desktop"
            self.assertFalse(alternate_monitor.exists(),
                             "stage() debe ocultar también el ID alternativo upstream")
            self.assertFalse(upstream_binary.exists(),
                             "stage() debe retirar el binario upstream duplicado")
            self.assertTrue(upstream_metainfo.exists(),
                            "stage() debe conservar los metadatos administrados por APT")
            self.assertTrue((root / "usr/share/metainfo/org.dylanos.process.metainfo.xml").is_file())
            self.assertFalse(stale_files.exists(),
                             "stage() debe borrar la entrada obsoleta org.dylanos.files.desktop (Archivos del workspace)")
            self.assertFalse(stale_konsole.exists(),
                             "stage() debe borrar el lanzador de Konsole")
            self.assertFalse(stale_konsolerc.exists(),
                             "stage() debe borrar el perfil skel de Konsole")
            self.assertIn("NoDisplay=true", stale_kitty.read_text(),
                          "stage() debe ocultar el lanzador genérico de Kitty")
            self.assertIn("NoDisplay=true", stale_im.read_text(),
                          "stage() debe ocultar el lanzador de ImageMagick")
            self.assertIn("NoDisplay=true", stale_kwallet.read_text(),
                          "stage() debe ocultar el lanzador de KWalletManager")
            self.assertFalse(stale_kwalletrc.exists(),
                             "KWallet debe seguir disponible como backend para plasma-nm y KIO")
            self.assertEqual((root / "etc/skel/.config/kdeglobals").read_text(), original)
            # 10 entradas originales + galería Widgets + navegador oficial.
            entries = sorted(p.name for p in (root / "usr/share/applications").glob("org.dylanos.*.desktop"))
            self.assertEqual(len(entries), 12, entries)
            self.assertIn("org.dylanos.browser.desktop", entries)
            self.assertIn("org.dylanos.widgets.desktop", entries)
            self.assertFalse(list(root.rglob("*.otf")))

    def test_staging_creates_shadow_when_the_chroot_lacks_it(self):
        """Un chroot sin /etc/shadow deja el ISO sin autenticación PAM."""
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "etc").mkdir(parents=True)
            (root / "etc/passwd").write_text(
                "root:x:0:0:root:/root:/bin/bash\n", encoding="utf-8")
            module.stage(root)
            shadow = root / "etc/shadow"
            self.assertTrue(shadow.is_file(),
                            "stage() debe crear /etc/shadow si el chroot no lo trae")
            content = shadow.read_text(encoding="utf-8")
            self.assertIn("root:*:", content)
            self.assertIn("dylan::19700:0:99999:7:::", content)
            self.assertEqual(shadow.stat().st_mode & 0o777, 0o640)

    def test_staging_preserves_an_existing_shadow_entry(self):
        """La contraseña ya fijada no se debe duplicar ni sobrescribir."""
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "etc").mkdir(parents=True)
            original = "root:$6$hash:19700:0:99999:7:::\ndylan::$6$hash:19700:0:99999:7:::\n"
            shadow = root / "etc/shadow"
            shadow.write_text(original, encoding="utf-8")
            module.stage(root)
            self.assertEqual(shadow.read_text(encoding="utf-8"), original)

    def test_installer_frontend_can_be_staged_from_temporary_dist(self):
        with tempfile.TemporaryDirectory() as folder:
            base = Path(folder)
            dist = base / "installer-build" / "dist"
            dist.mkdir(parents=True)
            (dist / "index.html").write_text("<html>fresh build</html>", encoding="utf-8")
            (dist / "assets").mkdir()
            (dist / "assets/app.js").write_text("console.log('fresh');", encoding="utf-8")
            root = base / "chroot"
            root.mkdir()
            staged = root / "usr/share/dylanos/installer/dist"
            staged.mkdir(parents=True)
            (staged / "obsolete.js").write_text("stale", encoding="utf-8")

            module.stage(root, dist)

            self.assertEqual((staged / "index.html").read_text(encoding="utf-8"),
                             "<html>fresh build</html>")
            self.assertEqual((staged / "assets/app.js").read_text(encoding="utf-8"),
                             "console.log('fresh');")
            self.assertFalse((staged / "obsolete.js").exists())
            # Staging reads the isolated build result; it neither rewrites nor
            # consumes the installer source tree. A later iso.sh restage with
            # no checkout dist must retain the frontend already in the chroot.
            source_dist = ROOT / "installer/dylanos-installer/dist"
            if source_dist.is_dir():
                self.assertTrue((source_dist / "index.html").is_file())
            else:
                module.stage(root)
                self.assertEqual((staged / "index.html").read_text(encoding="utf-8"),
                                 "<html>fresh build</html>")
            self.assertEqual((dist / "index.html").read_text(encoding="utf-8"),
                             "<html>fresh build</html>")

    def test_installer_frontend_rejects_empty_index(self):
        with tempfile.TemporaryDirectory() as folder:
            dist = Path(folder) / "dist"
            dist.mkdir()
            (dist / "index.html").touch()
            with self.assertRaises(FileNotFoundError):
                module.stage(Path(folder) / "chroot", dist)

    def test_crimson_glass_payload_and_autostart_are_idempotent(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            module.stage(root)
            plasma = root / "usr/share/plasma/desktoptheme/DylanOS-Crimson-Glass"
            aurorae = root / "usr/share/aurorae/themes/DylanOS-Crimson-Glass"
            required = [
                plasma / "metadata.json",
                plasma / "widgets/panel-background.svg",
                plasma / "translucent/widgets/panel-background.svg",
                plasma / "dialogs/background.svg",
                plasma / "translucent/dialogs/background.svg",
                aurorae / "DylanOS-Crimson-Glassrc",
                aurorae / "decoration.svg",
                aurorae / "close.svg",
                aurorae / "minimize.svg",
                aurorae / "maximize.svg",
                aurorae / "restore.svg",
            ]
            for path in required:
                self.assertTrue(path.is_file(), path)

            panel_tree = ET.parse(plasma / "translucent/widgets/panel-background.svg")
            panel_ids = {node.get("id") for node in panel_tree.iter()}
            for part in ("center", "top", "bottom", "left", "right", "topleft",
                         "topright", "bottomleft", "bottomright"):
                self.assertIn(part, panel_ids)
            self.assertIn("hint-stretch-borders", panel_ids)

            autostart = root / "etc/xdg/autostart/org.dylanos.crimson-glass.desktop"
            self.assertTrue(autostart.is_file())
            entry = autostart.read_text(encoding="utf-8")
            self.assertIn("Exec=dylanos-configuration --apply-crimson-glass --headless", entry)
            self.assertIn("OnlyShowIn=KDE;", entry)

            kwinrc = (root / "etc/skel/.config/kwinrc").read_text(encoding="utf-8")
            self.assertIn("blurEnabled=true", kwinrc)
            self.assertIn("slideEnabled=false", kwinrc)

            before = {path.relative_to(root): path.read_bytes() for path in required + [autostart]}
            module.stage(root)
            after = {path.relative_to(root): path.read_bytes() for path in required + [autostart]}
            self.assertEqual(after, before)

    def test_widgets_payload_never_ships_a_default_layout(self):
        """Los widgets llegan al ISO, pero el layout NO viaja en la imagen.

        Si el layout por defecto se escribiera en /etc/skel (o en cualquier
        ruta compartida), la sesión live —que copia el skel al home— mostraría
        los tres widgets, incumpliendo la regla crítica del encargo.
        """
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            module.stage(root)

            for applet in ("com.dylanos.widgets.info",
                           "com.dylanos.widgets.resources",
                           "com.dylanos.widgets.media"):
                base = root / "usr/share/plasma/plasmoids" / applet
                self.assertTrue((base / "metadata.json").is_file(), applet)
                self.assertTrue((base / "contents/ui/main.qml").is_file(), applet)
                # Librería común vendorizada: el plasmoid es autocontenido.
                self.assertTrue((base / "contents/ui/lib/WidgetTokens.js").is_file())

            script = root / "usr/lib/dylanos/dylanos-widget-layout"
            self.assertTrue(script.is_file())
            self.assertTrue(script.stat().st_mode & 0o111, "el script no es ejecutable")
            snapshot = root / "usr/lib/dylanos/dylanos-widget-snapshot"
            self.assertTrue(snapshot.is_file())
            self.assertTrue(snapshot.stat().st_mode & 0o111)
            self.assertTrue((root / "usr/share/dylanos/branding/logo.png").is_file())
            for kind, face in (("info", "InfoFace"), ("resources", "ResourcesFace"), ("media", "MediaFace")):
                self.assertTrue((root / "usr/share/plasma/plasmoids" / ("com.dylanos.widgets." + kind) / "contents/ui" / (face + ".qml")).is_file())

            autostart = root / "etc/xdg/autostart/org.dylanos.widgets.desktop"
            self.assertTrue(autostart.is_file())
            entry = autostart.read_text(encoding="utf-8")
            self.assertIn("--apply", entry)
            self.assertIn("OnlyShowIn=KDE;", entry)

            # Ninguna marca de layout en el skel ni en el home live.
            self.assertFalse((root / "etc/skel/.local/state/dylanos/widgets").exists())
            self.assertFalse((root / "home/dylan/.local/state/dylanos/widgets").exists())

            # El layout de Plasma sigue sin añadir widgets de escritorio: la
            # decisión live/instalado es de la sesión, no de la imagen.
            layout = (root / "usr/share/plasma/look-and-feel/org.dylanos.crimson"
                             "/contents/layouts/org.kde.plasma.desktop-layout.js").read_text(
                                 encoding="utf-8")
            for applet in ("com.dylanos.widgets.info",
                           "com.dylanos.widgets.resources",
                           "com.dylanos.widgets.media"):
                self.assertNotIn(applet, layout,
                                 "el layout de la imagen no debe crear widgets")

            before = {p.relative_to(root): p.read_bytes()
                      for p in [autostart, script]}
            module.stage(root)
            after = {p.relative_to(root): p.read_bytes()
                     for p in [autostart, script]}
            self.assertEqual(after, before, "el staging de widgets no es idempotente")

    def test_aurorae_window_buttons_use_shared_sources(self):
        shared = ROOT / "themes/aurorae/shared"
        variants = ("DylanOS-Crimson", "DylanOS-Crimson-Light", "DylanOS-Crimson-Glass", "DylanOS-Crimson-Glass-Light")
        for button in ("close", "minimize", "maximize", "restore"):
            source = shared / f"{button}.svg"
            self.assertTrue(source.is_file())
            for variant in variants:
                link = ROOT / "themes/aurorae" / variant / f"{button}.svg"
                self.assertTrue(link.is_symlink())
                self.assertEqual(link.resolve(), source.resolve())

    def test_live_home_is_reset_to_the_skeleton_not_merged(self):
        """El home del live es exactamente el skel, nunca un merge.

        Las sesiones de QA reales sobre el chroot dejan estado (kwinrc con
        blur desactivado, appletsrc runtime, caches, kwalletd…) que, si se
        fusiona con el skel, entra al ISO y rompe la identidad visual del
        live: el staging debe reiniciar el home completo.
        """
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            module.stage(root)
            skel_home = {p.relative_to(root / "etc/skel") for p in (root / "etc/skel").rglob("*")}
            self.assertTrue(skel_home, "El skel no puede estar vacío en este punto")

            # Simula la contaminación que deja una sesión de QA real: config
            # que desactiva el glass, layout de paneles runtime y caches.
            session_state = root / "home/dylan"
            (session_state / ".config").mkdir(parents=True, exist_ok=True)
            (session_state / ".config/kwinrc").write_text(
                "[Plugins]\nblurEnabled=false\n", encoding="utf-8")
            (session_state / ".config/plasma-org.kde.plasma.desktop-appletsrc").write_text(
                "[Containments][1]\n", encoding="utf-8")
            (session_state / ".cache/discover/qmlcache").mkdir(parents=True, exist_ok=True)
            (session_state / ".cache/discover/qmlcache/qa.qmlc").write_text("basura", encoding="utf-8")
            (session_state / ".bash_history").write_text("comandos de QA\n", encoding="utf-8")

            module.stage(root)

            staged_home = {p.relative_to(root / "home/dylan") for p in session_state.rglob("*")}
            self.assertEqual(staged_home, skel_home)
            self.assertNotIn("blurEnabled=false",
                             (session_state / ".config/kwinrc").read_text(encoding="utf-8"))
            self.assertFalse((session_state / ".bash_history").exists())
            self.assertFalse((session_state / ".cache").exists())

            # La identidad visual del live no puede depender de dueños root
            # heredados de builds con sudo: el home es del usuario 1000.
            kwinrc_mode = (session_state / ".config/kwinrc").stat().st_mode
            self.assertTrue(kwinrc_mode & 0o400)

    def test_aurorae_required_svg_elements(self):
        for variant in ("DylanOS-Crimson", "DylanOS-Crimson-Light", "DylanOS-Crimson-Glass", "DylanOS-Crimson-Glass-Light"):
            root = ROOT / "themes/aurorae" / variant
            for button in ("close", "minimize", "maximize", "restore"):
                tree = ET.parse(root / (button + ".svg"))
                self.assertIn("active-center", [node.get("id") for node in tree.iter()])
            tree = ET.parse(root / "decoration.svg")
            ids = {node.get("id") for node in tree.iter()}
            for suffix in ("center", "top", "bottom", "left", "right", "topleft", "topright", "bottomleft", "bottomright"):
                self.assertIn("decoration-" + suffix, ids)

    def test_staged_payload_is_readable_by_every_user(self):
        """Nada del payload puede quedar en 0600.

        Un main.qml del dock con modo 0600 llegó al ISO y Plasma respondió
        «Permission denied» al cargar el applet: el panel se quedaba sin dock y
        sin apps. El checkout puede tener archivos así (un editor con umask
        restrictivo los deja en 0600) y `shutil.copy2` conservaba el modo, de
        modo que el defecto volvía a colarse en cada build.
        """
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            module.stage(root)

            for relative in (
                "usr/share/plasma/plasmoids/com.dylanos.dock/contents/ui/main.qml",
                "usr/share/plasma/plasmoids/com.dylanos.widgets.shortcuts/contents/ui/main.qml",
                "usr/share/dylanos/workspace/backend.py",
            ):
                entry = root / relative
                self.assertTrue(entry.exists(), relative)
                mode = entry.stat().st_mode & 0o777
                self.assertTrue(
                    mode & 0o004,
                    f"{relative} quedó con modo {oct(mode)}: el usuario no puede leerlo",
                )

            # Ningún archivo staged del payload DylanOS puede quedar ilegible.
            for tree in ("usr/share/plasma", "usr/share/dylanos", "usr/lib/dylanos"):
                base = root / tree
                if not base.is_dir():
                    continue
                for entry in base.rglob("*"):
                    if entry.is_symlink() or not entry.is_file():
                        continue
                    mode = entry.stat().st_mode & 0o777
                    self.assertTrue(
                        mode & 0o004,
                        f"{entry.relative_to(root)} quedó con modo {oct(mode)}",
                    )

    def test_staging_repairs_permissions_left_by_an_old_chroot(self):
        """`build.sh --resume` debe corregir un chroot con archivos ilegibles."""
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            stale = root / "usr/share/plasma/plasmoids/com.dylanos.dock/contents/ui/main.qml"
            stale.parent.mkdir(parents=True)
            stale.write_text("// resto de un build anterior\n", encoding="utf-8")
            stale.chmod(0o600)

            module.stage(root)

            mode = stale.stat().st_mode & 0o777
            self.assertTrue(
                mode & 0o004,
                f"el staging no reparó los permisos heredados: modo {oct(mode)}",
            )


if __name__ == "__main__":
    unittest.main()
