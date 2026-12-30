"""Color de énfasis del sistema en las apps nativas de DylanOS.

Configuration guarda el acento en `kdeglobals [General] AccentColor`; cada app
lo publica en QML como `dylanosAccent` (dylanosaccent.h / dylanos_accent.py) y
ThemeTokens deriva de él todos los tonos con `tint()`.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOKENS = ROOT / "scripts/theme-tokens"
HEADER = TOKENS / "dylanosaccent.h"
PYMOD = TOKENS / "dylanos_accent.py"
# `qml` de /usr/bin puede ser el selector qtchooser; se prefiere el de Qt 6.
QML_RUNTIME = next((c for c in ("/usr/lib/qt6/bin/qml", "/usr/lib/x86_64-linux-gnu/qt6/bin/qml",
                                 shutil.which("qml6"), shutil.which("qml"))
                    if c and os.access(c, os.X_OK) and Path(c).resolve().name != "qtchooser"), None)

# App -> (copia del lector, main que lo instala, CMakeLists que lo compila)
CPP_HOSTS = {
    "calculator": ("apps/calculator/src/dylanosaccent.h", "apps/calculator/src/main.cpp", "apps/calculator/CMakeLists.txt"),
    "app-center": ("apps/dylanos-app-center/src/dylanosaccent.h", "apps/dylanos-app-center/src/main.cpp", "apps/dylanos-app-center/CMakeLists.txt"),
    "store": ("apps/dylanos-store/src/store/dylanosaccent.h", "apps/dylanos-store/src/store/main.cpp", "apps/dylanos-store/src/store/CMakeLists.txt"),
    "explorer": ("apps/dylanos-explorer/src/dylanosaccent.h", "apps/dylanos-explorer/src/main.cpp", "apps/dylanos-explorer/CMakeLists.txt"),
    "process": ("apps/dylanos-process/src/dylanosaccent.h", "apps/dylanos-process/src/main.cpp", "apps/dylanos-process/CMakeLists.txt"),
    "configuration": ("apps/dylanos-configuration/src/dylanosaccent.h", "apps/dylanos-configuration/src/main.cpp", "apps/dylanos-configuration/CMakeLists.txt"),
    "widgets": ("apps/dylanos-widgets/src/dylanosaccent.h", "apps/dylanos-widgets/src/main.cpp", "apps/dylanos-widgets/CMakeLists.txt"),
}
PY_HOSTS = {
    "workspace": ("apps/workspace/dylanos_accent.py", "apps/workspace/main.py"),
    "spotlight": ("apps/dylanos-spotlight/dylanos_accent.py", "apps/dylanos-spotlight/main.py"),
}
# Temas que deben depender del acento (y no de un crimson literal).
THEMES = {
    "apps/calculator/qml/Main.qml": "ThemeTokens.accent",
    "apps/dylanos-app-center/qml/Main.qml": "ThemeTokens.accent",
    "apps/dylanos-store/src/store/qml/theme/Colors.qml": "ThemeTokens.tint(",
    "apps/dylanos-explorer/qml/theme/Theme.qml": "ThemeTokens.accent",
    "apps/dylanos-process/qml/Theme.qml": "ThemeTokens.tint(",
    "apps/dylanos-spotlight/qml/Theme.qml": "ThemeTokens.accent",
    "apps/workspace/qml/Theme.qml": "ThemeTokens.crimson",
    "apps/dylanos-configuration/qml/theme/Theme.qml": "ThemeTokens.crimson",
    "apps/dylanos-widgets/qml/CatalogCard.qml": "ThemeTokens.accent",
}

try:
    sys.path.insert(0, str(TOKENS))
    os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
    from PySide6.QtCore import QCoreApplication, QUrl
    from PySide6.QtGui import QGuiApplication
    from PySide6.QtQml import QQmlComponent, QQmlEngine
    import dylanos_accent
    HAS_QT = True
except ImportError:
    HAS_QT = False


class AccentContractTest(unittest.TestCase):
    def test_copias_del_lector_identicas(self):
        canonical_h = HEADER.read_text(encoding="utf-8")
        for app, (copy, _main, _cmake) in CPP_HOSTS.items():
            with self.subTest(app=app):
                self.assertEqual((ROOT / copy).read_text(encoding="utf-8"), canonical_h,
                                 f"{copy} divergió de scripts/theme-tokens/dylanosaccent.h")
        canonical_py = PYMOD.read_text(encoding="utf-8")
        for app, (copy, _main) in PY_HOSTS.items():
            with self.subTest(app=app):
                self.assertEqual((ROOT / copy).read_text(encoding="utf-8"), canonical_py,
                                 f"{copy} divergió de scripts/theme-tokens/dylanos_accent.py")

    def test_hosts_publican_el_acento_antes_de_cargar_qml(self):
        for app, (_copy, main, cmake) in CPP_HOSTS.items():
            with self.subTest(app=app):
                text = (ROOT / main).read_text(encoding="utf-8")
                self.assertIn('#include "dylanosaccent.h"', text)
                install = text.find("DylanosAccent::install(&engine)")
                self.assertGreater(install, 0)
                loads = [i for i in (text.find("engine.load"), text.find("engine.loadFromModule")) if i >= 0]
                self.assertTrue(loads and install < min(loads), "install() debe ir antes de cargar QML")
                self.assertIn("dylanosaccent.h", (ROOT / cmake).read_text(encoding="utf-8"),
                              "AUTOMOC solo procesa el Q_OBJECT si el header está en las fuentes")
        for app, (_copy, main) in PY_HOSTS.items():
            with self.subTest(app=app):
                text = (ROOT / main).read_text(encoding="utf-8")
                self.assertIn("import dylanos_accent", text)
                install = text.find("dylanos_accent.install(engine)")
                self.assertGreater(install, 0)
                self.assertLess(install, text.find("engine.load("))

    def test_temas_siguen_el_acento(self):
        for path, needle in THEMES.items():
            with self.subTest(path=path):
                text = (ROOT / path).read_text(encoding="utf-8")
                self.assertIn("import ThemeTokens", text)
                self.assertIn(needle, text)
        tokens = (TOKENS / "ThemeTokens/ThemeTokens.qml").read_text(encoding="utf-8")
        self.assertIn("dylanosAccent", tokens)
        self.assertRegex(tokens, r"readonly property color crimson: accent\b")

    def test_sin_propiedades_on_mayuscula(self):
        # `onAccent`/`onCrimson` se leen como manejadores de señal y valen negro.
        files = [TOKENS / "ThemeTokens/ThemeTokens.qml"] + [ROOT / p for p in THEMES]
        for path in files:
            with self.subTest(path=path.name):
                self.assertNotRegex(path.read_text(encoding="utf-8"), r"property \w+ on[A-Z]\w*\s*:")

    def test_workspace_y_spotlight_resuelven_theme(self):
        # `import Theme` no existe en la ruta QML: se usa el qmldir del directorio.
        for d in ("apps/workspace/qml", "apps/dylanos-spotlight/qml"):
            with self.subTest(d=d):
                self.assertIn("singleton Theme 1.0 Theme.qml", (ROOT / d / "qmldir").read_text(encoding="utf-8"))
                for qml in (ROOT / d).glob("*.qml"):
                    self.assertNotRegex(qml.read_text(encoding="utf-8"), r"(?m)^import Theme$", qml.name)

    @unittest.skipUnless(QML_RUNTIME, "falta el runtime qml de Qt 6")
    def test_acento_de_fabrica_conserva_la_paleta(self):
        probe = (
            "import QtQuick\nimport ThemeTokens\nQtObject { Component.onCompleted: {\n"
            "  var out = [ThemeTokens.accent, ThemeTokens.crimsonHover, ThemeTokens.gradientTop,\n"
            "             ThemeTokens.glassBorder, ThemeTokens.tint('#070405'), ThemeTokens.accentText]\n"
            "  console.log('TOKENS ' + out.join(' ')); Qt.quit() } }\n"
        )
        with tempfile.TemporaryDirectory() as tmp:
            qml = Path(tmp) / "probe.qml"
            qml.write_text(probe, encoding="utf-8")
            env = dict(os.environ, QT_QPA_PLATFORM="offscreen")
            res = subprocess.run([QML_RUNTIME, "-I", str(TOKENS), str(qml)], capture_output=True, text=True, timeout=60, env=env)
        line = next((l for l in (res.stdout + res.stderr).splitlines() if "TOKENS " in l), "")
        self.assertEqual(line.split("TOKENS ", 1)[-1].split(),
                         ["#dc143c", "#ff4565", "#e81740", "#ff5274", "#070405", "#ffffff"], res.stderr)


@unittest.skipUnless(HAS_QT, "PySide6 required")
class AccentRuntimeTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QGuiApplication.instance() or QGuiApplication([])

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.old_env = {k: os.environ.get(k) for k in ("XDG_CONFIG_HOME", "DYLANOS_ACCENT")}
        os.environ["XDG_CONFIG_HOME"] = self.tmp.name
        os.environ.pop("DYLANOS_ACCENT", None)

    def tearDown(self):
        for k, v in self.old_env.items():
            if v is None:
                os.environ.pop(k, None)
            else:
                os.environ[k] = v
        self.tmp.cleanup()

    def write(self, body):
        path = Path(self.tmp.name) / "kdeglobals"
        tmp = path.with_suffix(".tmp")
        tmp.write_text(body, encoding="utf-8")
        os.replace(tmp, path)  # igual que kwriteconfig6 (QSaveFile)

    def spin(self, ms):
        end = time.monotonic() + ms / 1000
        while time.monotonic() < end:
            QCoreApplication.processEvents()
            time.sleep(0.01)

    def test_formatos_de_kdeglobals(self):
        self.assertEqual(dylanos_accent.current().name(), "#dc143c")
        self.write("[General]\nAccentColor=#2F7BE8\n")
        self.assertEqual(dylanos_accent.current().name(), "#2f7be8")
        self.write("[Colors:View]\nAccentColor=#2F7BE8\n[General]\nAccentColor=31,154,166\n")
        self.assertEqual(dylanos_accent.current().name(), "#1f9aa6")
        self.write("[General]\nAccentColor=rojo\n")
        self.assertEqual(dylanos_accent.current().name(), "#dc143c")
        os.environ["DYLANOS_ACCENT"] = "#7b4fe0"
        self.assertEqual(dylanos_accent.current().name(), "#7b4fe0")

    def test_qml_deriva_y_sigue_cambios_en_vivo(self):
        self.write("[General]\nAccentColor=#2f7be8\n")
        engine = QQmlEngine()
        engine.addImportPath(str(TOKENS))
        dylanos_accent.install(engine)
        comp = QQmlComponent(engine)
        comp.setData(b"import QtQuick\nimport ThemeTokens\nQtObject {\n"
                     b"  property color accent: ThemeTokens.accent\n"
                     b"  property color grad: ThemeTokens.gradientTop\n"
                     b"  property color text: ThemeTokens.accentText\n}\n", QUrl())
        obj = comp.create()
        self.assertIsNotNone(obj, comp.errorString())
        self.assertEqual(obj.property("accent").name(), "#2f7be8")
        self.assertEqual(obj.property("grad").name(), "#3d83e8")
        self.assertEqual(obj.property("text").name(), "#ffffff")
        self.write("[General]\nAccentColor=#f5a524\n")
        self.spin(600)
        self.assertEqual(obj.property("accent").name(), "#f5a524")
        self.assertEqual(obj.property("text").name(), "#0a0a0a")
        self.write("[General]\nColorScheme=DylanOSDark\n")
        self.spin(600)
        self.assertEqual(obj.property("grad").name(), "#e81740")


if __name__ == "__main__":
    unittest.main()
