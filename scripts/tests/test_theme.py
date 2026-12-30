"""Check the DylanOS Crimson GTK theme and the KDE color schemes."""
import configparser
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
GTK_THEME = ROOT / "themes/gtk/DylanOS-Crimson"
ICONS_THEME = ROOT / "themes/icons/DylanIcons-Crimson"


class DylanIconsThemeTest(unittest.TestCase):
    """DylanIcons — Solid Dark Red: tema de iconos nativo del explorador."""

    def test_structure_and_identity(self):
        self.assertTrue((ICONS_THEME / "index.theme").is_file())
        index_theme = (ICONS_THEME / "index.theme").read_text(encoding="utf-8")
        self.assertIn("Name=DylanIcons — Solid Dark Red", index_theme)
        self.assertIn("Inherits=", index_theme)
        # La cadena de herencia solo puede nombrar temas que existan en la imagen.
        # ePapirus/ePapirus-Dark no los instala papirus-icon-theme (solo aporta
        # Papirus, Papirus-Dark y Papirus-Light): el primer eslabón roto puede
        # dejar sin resolver iconos como firefox o vscode.
        heredados = index_theme.split("Inherits=", 1)[1].splitlines()[0].split(",")
        self.assertIn("Papirus-Dark", heredados)
        for inexistente in ("ePapirus-Dark", "ePapirus"):
            self.assertNotIn(
                inexistente, heredados,
                f"{inexistente} no existe en la imagen y rompe la herencia de iconos",
            )
        self.assertIn("Directories=places/scalable,mimes/scalable,mimes/symbolic,devices/scalable,status/symbolic",
                      index_theme)
        self.assertIn("[places/scalable]", index_theme)
        self.assertIn("[mimes/scalable]", index_theme)
        self.assertIn("[devices/scalable]", index_theme)
        self.assertIn("[status/symbolic]", index_theme)

    def test_explorer_icon_set_is_complete(self):
        required = [
            # carpetas y estados (abierta, remota, compartida)
            "places/scalable/folder.svg",
            "places/scalable/folder-open.svg",
            "places/scalable/folder-remote.svg",
            "places/scalable/folder-public.svg",
            "places/scalable/inode-directory.svg",
            # favoritos de navegación
            "places/scalable/user-home.svg",
            "places/scalable/folder-home.svg",
            "places/scalable/user-desktop.svg",
            "places/scalable/folder-documents.svg",
            "places/scalable/folder-download.svg",
            "places/scalable/folder-images.svg",
            "places/scalable/folder-music.svg",
            "places/scalable/folder-videos.svg",
            "places/scalable/folder-templates.svg",
            "places/scalable/folder-code.svg",
            "places/scalable/folder-public.svg",
            "places/scalable/network-server.svg",
            "places/scalable/network-workgroup.svg",
            # papelera (normal y llena)
            "places/scalable/user-trash.svg",
            "places/scalable/user-trash-full.svg",
            # unidades y equipos
            "devices/scalable/drive-harddisk.svg",
            "devices/scalable/drive-harddisk-root.svg",
            "devices/scalable/drive-removable-media.svg",
            "devices/scalable/drive-removable-media-usb.svg",
            "devices/scalable/drive-optical.svg",
            "devices/scalable/media-optical.svg",
            "devices/scalable/media-flash.svg",
            "devices/scalable/computer.svg",
            "devices/scalable/computer-laptop.svg",
            # tipos de archivo (nombres estándar XDG)
            "mimes/scalable/text-x-generic.svg",
            "mimes/scalable/text-plain.svg",
            "mimes/scalable/text-markdown.svg",
            "mimes/scalable/x-office-document.svg",
            "mimes/scalable/x-office-spreadsheet.svg",
            "mimes/scalable/x-office-presentation.svg",
            "mimes/scalable/application-pdf.svg",
            "mimes/scalable/image-x-generic.svg",
            "mimes/scalable/video-x-generic.svg",
            "mimes/scalable/audio-x-generic.svg",
            "mimes/scalable/application-zip.svg",
            "mimes/scalable/application-x-shellscript.svg",
            "mimes/scalable/application-x-executable.svg",
            "mimes/scalable/text-x-python.svg",
            "mimes/scalable/text-x-javascript.svg",
            "mimes/scalable/text-x-cpp.svg",
            # petición simbólica explícita
            "mimes/symbolic/text-x-generic-symbolic.svg",
        ]
        for relative in required:
            self.assertTrue((ICONS_THEME / relative).is_file(), relative)

    def test_license_and_attribution(self):
        copying = (ICONS_THEME / "COPYING").read_text(encoding="utf-8")
        self.assertIn("GNU GENERAL PUBLIC LICENSE", copying)
        self.assertIn("Version 3", copying)
        notice = (ICONS_THEME / "NOTICE").read_text(encoding="utf-8")
        # La atribución de origen vive solo aquí: archivo legal, no UI.
        self.assertIn("derivan de", notice)
        self.assertIn("GPL", notice)

    def test_rebranding_no_upstream_name_outside_the_notice(self):
        upstream_marker = "".join(("mac", "tahoe"))
        for path in ICONS_THEME.rglob("*"):
            if not path.is_file() or path.name in ("NOTICE", "COPYING"):
                continue
            self.assertNotIn(upstream_marker, path.read_text(encoding="utf-8", errors="ignore").lower(),
                             path)
            self.assertNotIn(upstream_marker, str(path).lower(), path)


class GtkThemeTest(unittest.TestCase):
    def test_structure_and_identity(self):
        self.assertTrue((GTK_THEME / "index.theme").is_file())
        index_theme = (GTK_THEME / "index.theme").read_text(encoding="utf-8")
        self.assertIn("Name=DylanOS Crimson", index_theme)
        self.assertIn("GtkTheme=DylanOS-Crimson", index_theme)
        # pone los controles de ventana a la izquierda; el tema lo declara.
        self.assertIn("ButtonLayout=close,minimize,maximize:menu", index_theme)

    def test_css_variants_use_crimson_identity(self):
        for gtk_version in ("gtk-3.0", "gtk-4.0"):
            css_path = GTK_THEME / gtk_version / "gtk.css"
            self.assertTrue(css_path.is_file(), css_path)
            css = css_path.read_text(encoding="utf-8")
            self.assertIn("#DC143C", css, gtk_version)
            self.assertIn("#0A0A0A", css, gtk_version)
            # Los colores del acento viejo (azul Netflix/violeta) ya no caben.
            self.assertNotIn("#E50914", css, gtk_version)
            self.assertNotIn("#e11d2a", css, gtk_version)
            # Sintaxis básica: cada regla abierta se cierra y no hay llaves huérfanas.
            self.assertEqual(css.count("{"), css.count("}"), gtk_version)

    def test_traffic_lights_style(self):
        for gtk_version in ("gtk-3.0", "gtk-4.0"):
            css = (GTK_THEME / gtk_version / "gtk.css").read_text(encoding="utf-8")
            for light in ("#FF5F57", "#FEBC2E", "#28C840"):
                self.assertIn(light, css, (gtk_version, light))


class ColorSchemeTest(unittest.TestCase):
    def test_schemes_use_crimson_accent(self):
        for scheme in ("DylanOSDark.colors", "DylanOSLight.colors"):
            path = ROOT / "themes/colors" / scheme
            self.assertTrue(path.is_file(), scheme)
            content = path.read_text(encoding="utf-8")
            self.assertIn("220,20,60", content, scheme)          # DC143C
            self.assertNotIn("10,132,255", content, scheme)      # azul viejo
            self.assertNotIn("0,122,255", content, scheme)       # azul stock

    def test_translucent_plasma_surfaces_keep_nine_patch_contract_and_soft_opacity(self):
        theme = ROOT / "themes/plasma/DylanOS-Crimson"
        desktop_entry = (theme / "metadata.desktop").read_text(encoding="utf-8")
        self.assertIn("[BlurBehindEffect]\nenabled=true", desktop_entry)
        # Los paneles del diseño Órbita son píldoras generadas por
        # scripts/gen-panel-background.py: nueve piezas, máscara para el
        # desenfoque, sombra y márgenes, con el relleno marcado para que
        # Crimson Glass ajuste su opacidad.
        for style in ("DylanOS-Crimson", "DylanOS-Crimson-Glass"):
            for relative in ("widgets/panel-background.svg", "translucent/widgets/panel-background.svg"):
                content = (ROOT / "themes/plasma" / style / relative).read_text(encoding="utf-8")
                for element in ("center", "topleft", "bottomright", "mask-center", "shadow-top",
                                "hint-top-margin", "thick-hint-top-margin", "hint-stretch-borders"):
                    self.assertIn(f'id="{element}"', content, (style, relative, element))
                self.assertIn('data-dylanos="relleno"', content)
                self.assertIn('A24,24', content)
                self.assertEqual(content.count("<g "), content.count("</g>"))
        for relative in ("translucent/dialogs/background.svg",):
            content = (theme / relative).read_text(encoding="utf-8")
            self.assertIn('<g opacity="0.84">', content)
            self.assertIn('id="center"', content)
            self.assertIn('id="hint-stretch-borders"', content)
            self.assertIn('id="hint-apply-color-scheme"', content)
            self.assertEqual(content.count("<g "), content.count("</g>"))

    def test_dark_scheme_keeps_neutral_backgrounds(self):
        content = (ROOT / "themes/colors/DylanOSDark.colors").read_text(encoding="utf-8")
        self.assertIn("30,30,32", content)                      # window neutral oscura
        self.assertIn("220,20,60", content.split("[WM]")[0])   # acento en colores, no solo en WM


class QmlBrandConsistencyTest(unittest.TestCase):
    def test_primary_qml_apps_share_the_system_accent(self):
        configuration = (ROOT / "apps/dylanos-configuration/qml/theme/Theme.qml").read_text(encoding="utf-8")
        explorer = (ROOT / "apps/dylanos-explorer/qml/theme/Theme.qml").read_text(encoding="utf-8")
        config_button = (ROOT / "apps/dylanos-configuration/qml/components/ActionButton.qml").read_text(encoding="utf-8")
        workspace_button = (ROOT / "apps/workspace/qml/ActionButton.qml").read_text(encoding="utf-8")
        personalization = (ROOT / "apps/dylanos-configuration/qml/pages/PersonalizationPage.qml").read_text(encoding="utf-8")
        tokens = (ROOT / "scripts/theme-tokens/ThemeTokens/ThemeTokens.qml").read_text(encoding="utf-8")
        # El acento sigue a Configuration (kdeglobals AccentColor); crimson es
        # el valor de fábrica y los tonos oficiales son la entrada de tint().
        self.assertIn('readonly property color brandCrimson: "#DC143C"', tokens)
        self.assertIn('crimsonHover: tint("#FF4565")', tokens)
        self.assertIn('crimsonPressed: tint("#A50F2E")', tokens)
        self.assertIn('property color accent: ThemeTokens.crimson', configuration)
        self.assertIn('property color accentStrong: ThemeTokens.crimsonHover', configuration)
        self.assertIn('property color accentPressed: ThemeTokens.crimsonPressed', configuration)
        self.assertIn('property color accent: ThemeTokens.accent', explorer)
        self.assertIn('property color accentBright: ThemeTokens.tint("#FF4565")', explorer)
        self.assertIn('Theme.accentPressed', config_button)
        self.assertIn('mouse.containsMouse ? Theme.accentStrong : Theme.accent', config_button)
        self.assertIn('hoverEnabled: true', config_button)
        self.assertIn('Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }', config_button)
        self.assertIn('Qt.lighter(control.palette.highlight, 1.18)', workspace_button)
        self.assertIn('"#DC143C"', personalization)
        for legacy in ("#e0182d", "#ff2a40", "#e0222d", "#ff4a55"):
            self.assertNotIn(legacy, configuration + explorer + config_button + workspace_button + personalization)


class StagedAppsUseCrimsonTest(unittest.TestCase):
    def test_no_legacy_accent_left_in_qml(self):
        legacy = ("#e11d2a", "#e3485b", "#E50914", "#e11d2e")
        for relative in ("apps/calculator/qml/Main.qml",
                         "apps/calculator/icons/org.dylanos.calculator.svg",
                         "themes/sddm/DylanOS-Crimson/Main.qml",
                         "apps/com.dylanos.dock/contents/ui/DockItemDelegate.qml",
                         "apps/dylanos-control-center/contents/ui/ControlCenterPanel.qml",
                         "apps/dylanos-control-center/contents/ui/NotificationsPanel.qml",
                         "apps/workspace/qml/Main.qml",
                         "apps/workspace/qml/SettingsPage.qml",
                         "apps/workspace/qml/ActionButton.qml",
                         "themes/sddm/DylanOS-SDDM/components/Clock.qml"):
            content = (ROOT / relative).read_text(encoding="utf-8")
            for color in legacy:
                self.assertNotIn(color, content, (relative, color))


class CrimsonGlassTest(unittest.TestCase):
    """El acabado Crimson-glass: marco translúcido + perfil de efectos de KWin."""

    glass_svg = None

    @classmethod
    def setUpClass(cls):
        cls.glass_svg = (ROOT / "themes/aurorae/DylanOS-Crimson-Glass/decoration.svg").read_text(encoding="utf-8")

    def test_glass_theme_is_a_complete_aurorae(self):
        theme = ROOT / "themes/aurorae/DylanOS-Crimson-Glass"
        entry = (theme / "metadata.desktop").read_text(encoding="utf-8")
        self.assertIn("X-KDE-PluginInfo-Name=DylanOS-Crimson-Glass", entry)
        self.assertIn("Name=DylanOS Crimson Glass", entry)
        for relative in ("DylanOS-Crimson-Glassrc", "close.svg", "minimize.svg", "maximize.svg", "restore.svg"):
            self.assertTrue((theme / relative).is_file(), relative)

    def test_glass_light_theme_is_a_complete_aurorae(self):
        theme = ROOT / "themes/aurorae/DylanOS-Crimson-Glass-Light"
        entry = (theme / "metadata.desktop").read_text(encoding="utf-8")
        self.assertIn("X-KDE-PluginInfo-Name=DylanOS-Crimson-Glass-Light", entry)
        self.assertIn("Name=DylanOS Crimson Glass Light", entry)
        for relative in ("DylanOS-Crimson-Glass-Lightrc", "close.svg", "minimize.svg", "maximize.svg", "restore.svg"):
            self.assertTrue((theme / relative).is_file(), relative)

    def test_glass_decorations_use_aurorae_safe_solid_fills(self):
        self.assertNotIn("<linearGradient", self.glass_svg)
        self.assertNotIn("url(#", self.glass_svg)
        light_svg = (ROOT / "themes/aurorae/DylanOS-Crimson-Glass-Light/decoration.svg").read_text(encoding="utf-8")
        self.assertNotIn("<linearGradient", light_svg)
        self.assertNotIn("url(#", light_svg)
        self.assertIn('fill="#d8d5dd"', light_svg)
        self.assertIn('fill="#cfa9b6"', light_svg)
        self.assertIn('fill="#eef0f6"', light_svg)

    def test_active_and_inactive_frames_are_distinguishable(self):
        # Activa: filo grafito con rastro crimson. Inactiva: neutra y más opaca.
        def patch(prefix):
            return re.search(r'id="%sleft"[^>]*fill="(#[0-9a-f]{6})" fill-opacity="([\d.]+)"' % prefix,
                             self.glass_svg).groups()
        active_fill, active_alpha = patch("decoration-")
        inactive_fill, inactive_alpha = patch("decoration-inactive-")
        self.assertEqual(active_fill, "#2a141d")
        self.assertEqual(inactive_fill, "#1b1a1f")
        self.assertLess(float(active_alpha), float(inactive_alpha))
        rc = (ROOT / "themes/aurorae/DylanOS-Crimson-Glass/DylanOS-Crimson-Glassrc").read_text(encoding="utf-8")
        self.assertIn("ActiveTextColor=224,224,230", rc)

    def test_visible_patches_are_translucent_and_masks_stay_opaque(self):
        # La máscara es lo que KWin convierte en región de desenfoque: si fuera
        # translúcida, el vidrio de cualquier app dejaría de verse.
        for element in re.finditer(r'<(rect|path) id="((?:decoration|mask)-[a-z-]+)"[^>]*>', self.glass_svg):
            opaque_frame = element.group(2).startswith(("decoration-opaque-", "mask-"))
            alpha = re.search(r'fill-opacity="([\d.]+)"', element.group(0))
            if opaque_frame:
                self.assertIsNone(alpha, element.group(2))
            else:
                self.assertIsNotNone(alpha, element.group(2))
                self.assertLess(float(alpha.group(1)), 1.0, element.group(2))

    def test_glass_keeps_the_full_nine_patch_contract(self):
        self.assertEqual(self.glass_svg.count("<g "), self.glass_svg.count("</g>"))
        for prefix in ("decoration-", "decoration-inactive-", "decoration-opaque-",
                       "decoration-opaque-inactive-", "mask-"):
            for part in ("topleft", "top", "topright", "left", "center", "right",
                         "bottomleft", "bottom", "bottomright"):
                self.assertIn('id="%s%s"' % (prefix, part), self.glass_svg, prefix + part)

    def test_skel_pins_the_glass_profile(self):
        kwinrc = configparser.ConfigParser(interpolation=None)
        kwinrc.optionxform = str
        kwinrc.read(ROOT / "configs/plasma/skel/kwinrc")
        self.assertEqual(kwinrc.get("org.kde.kdecoration2", "theme"), "__aurorae__svg__DylanOS-Crimson-Glass")
        self.assertEqual(kwinrc.get("Plugins", "blurEnabled"), "true")
        self.assertEqual(kwinrc.get("Plugins", "translucencyEnabled"), "true")
        # BlurStrength solo admite 1-15; fuera de rango es UB (SIGSEGV en BlurEffect)
        self.assertEqual(kwinrc.get("Effect-blur", "BlurStrength"), "7")
        self.assertEqual(kwinrc.get("Effect-blur", "NoiseStrength"), "4")
        self.assertEqual(kwinrc.get("Plugins", "slideEnabled"), "false")
        self.assertEqual(kwinrc.get("Plugins", "glideEnabled"), "false")
        self.assertEqual(kwinrc.get("Plugins", "slidingpopupsEnabled"), "false")
        self.assertEqual(kwinrc.get("Effect-translucency", "Inactive"), "80")
        self.assertEqual(kwinrc.get("Effect-translucency", "Dialogs"), "85")

    def test_look_and_feel_defaults_avoid_ignored_kwinrc_groups(self):
        defaults = (ROOT / "themes/lookandfeel/org.dylanos.crimson/contents/defaults").read_text(encoding="utf-8")
        self.assertIn("__aurorae__svg__DylanOS-Crimson-Glass", defaults)
        # LookAndFeelManager solo lee una lista fija de claves: los grupos de
        # efectos del `defaults` se descartan y no configuran el compositor.
        self.assertNotIn("[kwinrc][Effect-", defaults)
        self.assertNotIn("[kwinrc][Plugins]", defaults)

    def test_theme_switch_keeps_the_glass_frame(self):
        backend = (ROOT / "apps/workspace/backend.py").read_text(encoding="utf-8")
        self.assertIn("DylanOS-Crimson-Glass", backend)
        self.assertIn("kwinDecoration", backend)


class SessionWrapperTest(unittest.TestCase):
    """El wrapper de sesión X11 debe mantener viva la sesión en VM.

    KWin 6.3 no soporta QPainter compositing en X11 y, con KWIN_COMPOSE
    definido y no cumplible, KWin ejecuta qApp->quit(): escritorio negro
    (solo queda el welcome, que es un proceso aparte). En VM el render
    software de Mesa mantiene el compositor OpenGL real.
    """

    def test_wrapper_never_requests_an_unsupported_compositor(self):
        wrapper = (ROOT / "scripts/stage.py").read_text(encoding="utf-8")
        self.assertIn("unset KWIN_COMPOSE", wrapper)
        self.assertNotIn("export KWIN_COMPOSE=", wrapper)
        self.assertIn("export LIBGL_ALWAYS_SOFTWARE=1", wrapper)


if __name__ == "__main__":
    unittest.main()
