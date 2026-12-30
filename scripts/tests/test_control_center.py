"""Centro de Control nativo: React (QJSEngine + QPainter) + núcleo Rust + contenedor Qt."""
import json
import os
import re
import shutil
import struct
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "apps/dylanos-control-center-app"
PLASMOID = ROOT / "apps/dylanos-control-center"
RENDERER = ROOT / "apps/dylanos-welcome/shell"


def source_files():
    for sub in ("shell", "core/src", "ui/src"):
        yield from (p for p in (APP / sub).rglob("*") if p.is_file())
    yield APP / "CMakeLists.txt"
    yield APP / "ui/package.json"
    yield APP / "core/Cargo.toml"


class ControlCenterNativeContract(unittest.TestCase):
    def test_no_browser_engine_underneath(self):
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
        self.assertTrue((APP / "core/Cargo.lock").is_file(), "cargo --locked necesita Cargo.lock")

    def test_shares_the_welcome_renderer(self):
        cmake = (APP / "CMakeLists.txt").read_text()
        self.assertIn("dylanos-welcome/shell", cmake)
        self.assertFalse((APP / "shell/scenewidget.cpp").exists(), "el renderizador no se duplica")
        scene = (RENDERER / "scenewidget.cpp").read_text()
        self.assertIn('"onDrag"', scene)
        self.assertIn('"onDragEnd"', scene)
        self.assertIn("preferredSize", (RENDERER / "scenewidget.h").read_text())

    def test_actions_are_real_commands(self):
        core = "\n".join(p.read_text() for p in (APP / "core/src").glob("*.rs"))
        for tool in ("nmcli", "bluetoothctl", "pactl", "playerctl", "kwriteconfig6",
                     "plasma-apply-colorscheme", "org.kde.Solid.PowerManagement", "brightnessctl"):
            self.assertIn(tool, core, tool)
        self.assertIsNone(re.search(r'run\("(ba)?sh"|Command::new\("(ba)?sh"|spawn_detached\("(ba)?sh"', core),
                          "sin shell: los argumentos van separados")
        ui = "\n".join(p.read_text() for p in (APP / "ui/src").rglob("*.ts*"))
        self.assertNotIn("Math.random", ui, "sin datos simulados en la app real")
        self.assertNotIn("DylanNet", ui)

    def test_settings_go_through_dylanos_configuration(self):
        system = (APP / "core/src/system.rs").read_text()
        for page in ("network", "bluetooth", "sound", "display", "notifications"):
            self.assertIn(f'"--page", "{page}"', system)
        self.assertNotIn("systemsettings", system)
        self.assertNotIn("kcmshell6", system)

    def test_plasmoid_launches_native_app_with_fallback(self):
        main = (PLASMOID / "contents/ui/main.qml").read_text()
        self.assertIn('launcher.connectSource("dylanos-control-center # " + Date.now())', main)
        self.assertIn("root.expanded = !root.expanded", main)
        self.assertFalse((PLASMOID / "prototipos").exists(), "los prototipos no se instalan con el plasmoid")
        self.assertTrue((APP / "prototipos/index.html").is_file())

    def test_build_script_compiles_and_installs(self):
        build = (ROOT / "scripts/build.sh").read_text()
        self.assertIn('apps/dylanos-control-center-app/ui" && npm ci', build)
        self.assertIn("-DDYLANOS_RENDERER_DIR=/tmp/dylanos-src/dylanos-welcome/shell", build)
        self.assertIn("cmake --install /tmp/dylanos-src/dylanos-control-center-app/build", build)
        self.assertIn("apt-get -y purge liblayershellqtinterface-dev libkf6windowsystem-dev", build)
        self.assertLess(build.index("cmake --install /tmp/dylanos-src/dylanos-welcome/build"),
                        build.index("dylanos-control-center-app/build -GNinja"))

    @unittest.skipUnless(shutil.which("desktop-file-validate"), "desktop-file-validate no disponible")
    def test_desktop_entry_is_valid(self):
        r = subprocess.run(["desktop-file-validate", str(APP / "org.dylanos.controlcenter.desktop")],
                           capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    @unittest.skipUnless(shutil.which("cargo"), "cargo no disponible")
    def test_rust_core_unit_tests(self):
        r = subprocess.run(["cargo", "test", "--offline", "--manifest-path", str(APP / "core/Cargo.toml")],
                           capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    @unittest.skipUnless(shutil.which("cargo"), "cargo no disponible")
    def test_probe_returns_complete_state(self):
        r = subprocess.run(["cargo", "run", "-q", "--offline", "--manifest-path", str(APP / "core/Cargo.toml"),
                            "--bin", "dylanos-control-center-probe", "state"],
                           capture_output=True, text=True, timeout=120)
        self.assertEqual(r.returncode, 0, r.stderr)
        state = json.loads(r.stdout)
        for key in ("wifi", "bluetooth", "audio", "brightness", "media", "focus", "appearance", "kdeconnect", "launchers"):
            self.assertIn(key, state)
            if key != "launchers":
                self.assertIsInstance(state[key].get("available"), bool, key)

    @unittest.skipUnless(os.environ.get("DYLANOS_CONTROL_CENTER_BIN"), "DYLANOS_CONTROL_CENTER_BIN no definido")
    def test_renders_offscreen(self):
        bundle = APP / "ui/dist/control-center.js"
        self.assertTrue(bundle.is_file(), "ejecuta npm run build en ui/")
        with tempfile.TemporaryDirectory() as tmp:
            shot = Path(tmp) / "cc.png"
            env = dict(os.environ, QT_QPA_PLATFORM="offscreen")
            r = subprocess.run([os.environ["DYLANOS_CONTROL_CENTER_BIN"], "--bundle", str(bundle),
                                "--screenshot", str(shot), "--delay", "1200"],
                               capture_output=True, text=True, env=env, timeout=60)
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertNotIn("Error", r.stderr)
            with shot.open("rb") as f:
                header = f.read(24)
            width, height = struct.unpack(">II", header[16:24])
            self.assertEqual(width, 476)
            self.assertGreater(height, 500)


if __name__ == "__main__":
    unittest.main()
