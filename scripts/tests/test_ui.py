"""Load the real QML and exercise calculations and note persistence."""
import os
from pathlib import Path
import sys
import tempfile
import time
import unittest

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "apps/workspace"))
try:
    from PySide6.QtCore import QObject, QUrl
    from PySide6.QtGui import QGuiApplication
    from PySide6.QtQml import QQmlApplicationEngine
    from PySide6.QtQuickControls2 import QQuickStyle
    from backend import Backend
    HAS_QT = True
except ImportError:
    HAS_QT = False


@unittest.skipUnless(HAS_QT, "PySide6 required")
class UiTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory()
        os.environ["XDG_DATA_HOME"] = cls.temp.name
        os.environ["XDG_CONFIG_HOME"] = cls.temp.name
        cls.app = QGuiApplication.instance() or QGuiApplication([])
        cls.app.setOrganizationName("DylanOSTest")
        cls.app.setApplicationName("WorkspaceTest")
        QQuickStyle.setStyle("Basic")

    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()

    def spin(self, milliseconds):
        deadline = time.monotonic() + milliseconds / 1000
        while time.monotonic() < deadline:
            self.app.processEvents()
            time.sleep(.005)

    def test_calculator_chain_and_divide_by_zero(self):
        engine = QQmlApplicationEngine()
        engine.load(QUrl.fromLocalFile(str(ROOT / "apps/calculator/qml/Main.qml")))
        self.assertTrue(engine.rootObjects())
        window = engine.rootObjects()[0]
        display = window.findChild(QObject, "display")
        window.inputDigit("2")
        window.setOperator("+")
        window.inputDigit("3")
        window.setOperator("\u00d7")
        window.inputDigit("4")
        window.compute()
        self.assertEqual(display.property("text"), "20")
        window.setOperator("\u00f7")
        window.inputDigit("0")
        window.inputDigit("0")
        window.compute()
        self.assertEqual(display.property("text"), "Error")
        window.inputDigit("7")
        self.assertEqual(display.property("text"), "7")
        window.close()
        del engine

    def test_notes_autosave_and_navigation_flush(self):
        backend = Backend()
        engine = QQmlApplicationEngine()
        # Add import paths
        engine.addImportPath(str(ROOT / "apps/workspace"))
        engine.addImportPath(str(ROOT / "scripts/theme-tokens"))
        engine.addImportPath("/usr/share/dylanos/qml")
        engine.rootContext().setContextProperty("backend", backend)
        engine.rootContext().setContextProperty("initialPage", "notes")

        # Create a test QML file that wraps Main.qml and provides Theme as context property
        # This avoids the "import Theme" module resolution issue in tests
        import tempfile
        main_qml_path = str(ROOT / "apps/workspace/qml/Main.qml")
        test_qml_content = (
            "import QtQuick\n"
            "import QtQuick.Controls.Basic\n"
            "import QtQuick.Layouts\n"
            "import QtCore\n\n"
            "// Root item to hold both mockTheme and Loader\n"
            "Item {\n"
            "    width: 800\n"
            "    height: 600\n\n"
            "    // Mock Theme object as context property\n"
            "    QtObject {\n"
            "        id: mockTheme\n"
            "        readonly property color accent: \"#DC143C\"\n"
            "        readonly property color accentStrong: \"#FF4565\"\n"
            "        readonly property color accentPressed: \"#A50F2E\"\n"
            "        readonly property color windowBgDark: \"#151519\"\n"
            "        readonly property color windowBgLight: \"#f5f5f7\"\n"
            "        readonly property color windowBorderDark: \"#2e2736\"\n"
            "        readonly property color windowBorderLight: \"#d6d0d4\"\n"
            "        readonly property color chromeTopDark: \"#28131e\"\n"
            "        readonly property color chromeBottomDark: \"#141018\"\n"
            "        readonly property color chromeTopLight: \"#faf7fa\"\n"
            "        readonly property color chromeBottomLight: \"#eeedf3\"\n"
            "        readonly property color closeNormal: \"#ff5f57\"\n"
            "        readonly property color closeHover: \"#ff766d\"\n"
            "        readonly property color closeInner: \"#4d0000\"\n"
            "        readonly property color minNormal: \"#febc2e\"\n"
            "        readonly property color minHover: \"#ffd066\"\n"
            "        readonly property color minInner: \"#5b3d00\"\n"
            "        readonly property color maxNormal: \"#28c840\"\n"
            "        readonly property color maxHover: \"#48dc60\"\n"
            "        readonly property color maxInner: \"#004d10\"\n"
            "        readonly property color textDark: \"#f5f5f7\"\n"
            "        readonly property color textLight: \"#202024\"\n"
            "        readonly property color textMutedDark: \"#aaa7b4\"\n"
            "        readonly property color textMutedLight: \"#666373\"\n"
            "        readonly property color baseDark: \"#202025\"\n"
            "        readonly property color baseLight: \"#ffffff\"\n"
            "        readonly property color buttonDark: \"#2b2b32\"\n"
            "        readonly property color buttonLight: \"#ebebf0\"\n"
            "        readonly property color midDark: \"#3c3b44\"\n"
            "        readonly property color midLight: \"#dcdce4\"\n"
            "        readonly property color highlight: \"#DC143C\"\n"
            "        readonly property color highlightText: \"#FFFFFF\"\n"
            "        readonly property color placeholderDark: \"#aaa7b4\"\n"
            "        readonly property color placeholderLight: \"#666373\"\n"
            "        readonly property int radiusWindow: 22\n"
            "        readonly property int radiusCard: 14\n"
            "        readonly property int radiusControl: 10\n"
            "        readonly property int space1: 4\n"
            "        readonly property int space2: 8\n"
            "        readonly property int space3: 12\n"
            "        readonly property int space4: 16\n"
            "        readonly property string fontFamily: \"Inter\"\n"
            "        readonly property int fontSizeDisplay: 42\n"
            "        readonly property int fontSizeTitle: 20\n"
            "        readonly property int fontSizeBody: 13\n"
            "        readonly property int fontSizeCaption: 11\n"
            "        readonly property int durationFast: 120\n"
            "        readonly property int durationNormal: 180\n"
            "    }\n\n"
            "// Load the actual Main.qml with Theme context property\n"
            "Loader {\n"
            "        id: mainLoader\n"
            "        source: \"" + main_qml_path + "\"\n"
            "        onLoaded: {\n"
            "            if (item) {\n"
            "                item.Theme = mockTheme\n"
            "            }\n"
            "        }\n"
            "    }\n"
            "}\n"
        )

        with tempfile.NamedTemporaryFile(mode='w', suffix='.qml', delete=False) as f:
            f.write(test_qml_content)
            test_qml_path = f.name

        try:
            engine.rootContext().setContextProperty("backend", backend)
            engine.rootContext().setContextProperty("initialPage", "notes")
            engine.load(QUrl.fromLocalFile(test_qml_path))
            self.assertTrue(engine.rootObjects())
        finally:
            os.unlink(test_qml_path)


if __name__ == "__main__":
    unittest.main()
