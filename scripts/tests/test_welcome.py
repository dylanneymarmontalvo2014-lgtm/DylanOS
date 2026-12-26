"""DylanOS Welcome: app nativa React + Rust que sustituye a KDE Plasma Welcome."""
import importlib.util
import json
import os
import shutil
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "apps/dylanos-welcome"
spec = importlib.util.spec_from_file_location("stage", ROOT / "scripts/stage.py")
stage_module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(stage_module)

FORBIDDEN_ENGINES = ("webengine", "webkit", "chromium", "electron", "tauri", "wry", "cef")


def source_files():
    for sub in ("shell", "core/src", "ui/src"):
        yield from (p for p in (APP / sub).rglob("*") if p.is_file())
    yield APP / "CMakeLists.txt"
    yield APP / "ui/package.json"
    yield APP / "core/Cargo.toml"


class WelcomeNativeContract(unittest.TestCase):
    def test_no_browser_engine_underneath(self):
        import re
        pattern = re.compile(
            r"(#include\s*<Q(t)?Web(Engine|Kit|View)|Qt6::Web|find_package\(.*Web|webkit2gtk|\"electron\"|tauri|\bwry\b|QWebEngine)",
            re.IGNORECASE)
        for path in source_files():
            text = path.read_text(encoding="utf-8", errors="ignore")
            self.assertIsNone(pattern.search(text), f"{path.relative_to(ROOT)} depende de un motor web")
        deps = json.loads((APP / "ui/package.json").read_text())
        self.assertEqual(sorted(deps["dependencies"]), ["react", "react-reconciler"])

    def test_core_has_no_dependencies(self):
        cargo = (APP / "core/Cargo.toml").read_text()
        block = cargo.split("[dependencies]", 1)[1].split("[profile", 1)[0]
        self.assertEqual([l for l in block.splitlines() if l.strip() and not l.strip().startswith("#")], [])

    @unittest.skipUnless(shutil.which("cargo"), "cargo no disponible")
    def test_rust_core_unit_tests(self):
        r = subprocess.run(["cargo", "test", "--offline", "--manifest-path", str(APP / "core/Cargo.toml")],
                           capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    @unittest.skipUnless(shutil.which("cargo"), "cargo no disponible")
    def test_core_reports_only_installed_apps(self):
        subprocess.run(["cargo", "build", "--release", "--offline", "--manifest-path", str(APP / "core/Cargo.toml")],
                       check=True, capture_output=True)
        probe = APP / "core/target/release/dylanos-welcome-probe"
        env = dict(os.environ, DYLANOS_APPLICATIONS_DIRS=str(APP / "tests/fixtures/applications"))
        out = subprocess.run([str(probe), "apps", "org.dylanos.explorer,org.dylanos.noexiste,org.dylanos.store"],
                             capture_output=True, text=True, env=env, check=True).stdout
        ids = [a["id"] for a in json.loads(out)]
        self.assertEqual(ids, ["org.dylanos.explorer", "org.dylanos.store"])

    def test_auto_close_after_five_seconds(self):
        closed = (APP / "ui/src/pages/ClosedScreen.tsx").read_text()
        self.assertIn("AUTO_CLOSE_SECONDS = 5", closed)
        self.assertIn("windowCommand('close')", closed)
        self.assertIn("Abrir de nuevo DylanOS Welcome", closed)
        self.assertIn("onClick={reopen}", closed)

    @unittest.skipUnless(shutil.which("npx") and (APP / "ui/node_modules").is_dir(), "dependencias de ui/ no instaladas")
    def test_ui_typechecks(self):
        r = subprocess.run(["npx", "tsc", "--noEmit"], cwd=APP / "ui", capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    @unittest.skipUnless(os.environ.get("DYLANOS_WELCOME_BIN"), "DYLANOS_WELCOME_BIN no definido (binario compilado)")
    def test_native_binary_closes_itself(self):
        """Pulsa «Explorar DylanOS» y comprueba que la ventana se cierra sola en ~5 s."""
        import time
        state = tempfile.mkdtemp()
        env = dict(os.environ, QT_QPA_PLATFORM="offscreen", XDG_STATE_HOME=state,
                   DYLANOS_WELCOME_ASSETS=str(APP / "assets"),
                   DYLANOS_APPLICATIONS_DIRS=str(APP / "tests/fixtures/applications"))
        start = time.time()
        r = subprocess.run([os.environ["DYLANOS_WELCOME_BIN"], "--bundle", str(APP / "ui/dist/welcome.js"),
                            "--size", "1180x780", "--eval", "__goto(5)", "--click", "730,482"],
                           env=env, capture_output=True, text=True, timeout=30)
        elapsed = time.time() - start
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertGreater(elapsed, 5.0)
        self.assertLess(elapsed, 9.0)
        self.assertTrue((Path(state) / "dylanos/welcome-seen").exists())


class WelcomeStaging(unittest.TestCase):
    def test_desktop_entry_and_icon(self):
        text = (APP / "org.dylanos.welcome.desktop").read_text()
        self.assertIn("Name=DylanOS Welcome", text)
        self.assertIn("Exec=dylanos-welcome", text)
        self.assertIn("Icon=org.dylanos.welcome", text)
        ET.parse(APP / "assets/icons/org.dylanos.welcome.svg")  # XML válido
        for size in (48, 64, 128, 256):
            self.assertTrue((APP / f"assets/icons/org.dylanos.welcome-{size}.png").is_file())

    def test_staging_replaces_plasma_welcome(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            legacy = [root / "usr/share/applications/org.kde.plasma-welcome.desktop",
                      root / "etc/xdg/autostart/org.kde.plasma-welcome.desktop",
                      root / "usr/share/applications/org.dylanos.welcome.desktop"]
            for f in legacy:
                f.parent.mkdir(parents=True, exist_ok=True)
                f.write_text("[Desktop Entry]\nType=Application\nName=viejo\nExec=plasma-welcome\n")
            wrapper = root / "usr/bin/dylanos-welcome"
            wrapper.parent.mkdir(parents=True, exist_ok=True)
            wrapper.write_text("#!/bin/sh\ndylanos --page welcome\n")
            stage_module.stage(root)
            self.assertFalse(legacy[0].exists(), "Plasma Welcome debe desaparecer del menú")
            self.assertFalse(legacy[1].exists(), "Plasma Welcome no debe arrancar con la sesión")
            desktop = (root / "usr/share/applications/org.dylanos.welcome.desktop").read_text()
            self.assertIn("Name=DylanOS Welcome", desktop)
            self.assertNotIn("dylanos --page welcome", desktop)
            autostart = (root / "etc/xdg/autostart/org.dylanos.welcome.desktop").read_text()
            self.assertIn("Exec=/usr/bin/dylanos-welcome --first-run", autostart)
            self.assertIn("OnlyShowIn=KDE;", autostart)
            self.assertTrue((root / "usr/share/icons/hicolor/scalable/apps/org.dylanos.welcome.svg").is_file())
            self.assertTrue((root / "usr/share/icons/hicolor/128x128/apps/org.dylanos.welcome.png").is_file())
            # El wrapper sh antiguo ya no lo escribe stage.py (lo instala el CMake de la app).
            self.assertNotIn("dylanos --page welcome", wrapper.read_text() if wrapper.exists() else "")

    def test_build_replaces_plasma_welcome_package(self):
        build = (ROOT / "scripts/build.sh").read_text()
        self.assertIn("apt-get -y purge plasma-welcome", build)
        self.assertIn("apps/dylanos-welcome", build)
        self.assertIn("cargo build --release --offline --locked", build)


if __name__ == "__main__":
    unittest.main()
