"""Comprueba el cambio de fondo al alternar el tema y el respeto al fondo propio."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts/dylanos-theme-wallpaper"


class ThemeWallpaperTest(unittest.TestCase):
    def test_both_theme_switches_and_default_layout_use_official_wallpapers(self):
        service = (ROOT / "apps/dylanos-configuration/src/services/SystemService.cpp").read_text()
        workspace = (ROOT / "apps/workspace/backend.py").read_text()
        layout = (ROOT / "themes/lookandfeel/org.dylanos.crimson/contents/layouts/org.kde.plasma.desktop-layout.js").read_text()
        self.assertIn('QProcess::startDetached(QStringLiteral("dylanos-theme-wallpaper")', service)
        self.assertIn('subprocess.run(["dylanos-theme-wallpaper"]', workspace)
        self.assertIn('desktop.writeConfig("Image", "file:///usr/share/wallpapers/DylanOS/DylanOS-Dark.png")', layout)

    def test_dark_light_and_custom_wallpaper(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            config = root / "config"
            walls = root / "wallpapers"
            bin_dir = root / "bin"
            for directory in (config, walls, bin_dir):
                directory.mkdir()
            for variant in ("Dark", "Light"):
                (walls / f"DylanOS-{variant}.png").touch()
            capture = root / "applied"
            command = bin_dir / "plasma-apply-wallpaperimage"
            command.write_text('#!/bin/sh\nprintf "%s\\n" "$1" >> "$DYLANOS_TEST_CAPTURE"\n')
            command.chmod(0o755)
            env = dict(os.environ, XDG_CONFIG_HOME=str(config),
                       DYLANOS_WALLPAPER_DIR=str(walls),
                       DYLANOS_TEST_CAPTURE=str(capture),
                       PATH=f"{bin_dir}:{os.environ['PATH']}")
            appletsrc = config / "plasma-org.kde.plasma.desktop-appletsrc"
            appletsrc.write_text("[Containments][1][Wallpaper][org.kde.image][General]\n"
                                 f"Image=file://{walls}/DylanOS-Dark.png\n")

            (config / "kdeglobals").write_text("[General]\nColorScheme=DylanOSDark\n")
            subprocess.run([str(SCRIPT)], check=True, env=env)
            self.assertEqual(capture.read_text().splitlines(), [str(walls / "DylanOS-Dark.png")])

            (config / "kdeglobals").write_text("[General]\nColorScheme=DylanOSLight\n")
            subprocess.run([str(SCRIPT)], check=True, env=env)
            self.assertEqual(capture.read_text().splitlines()[-1], str(walls / "DylanOS-Light.png"))

            appletsrc.write_text("[Containments][1][Wallpaper][org.kde.image][General]\n"
                                 "Image=file:///home/usuario/fondo-propio.png\n")
            subprocess.run([str(SCRIPT)], check=True, env=env)
            self.assertEqual(len(capture.read_text().splitlines()), 2)


if __name__ == "__main__":
    unittest.main()
