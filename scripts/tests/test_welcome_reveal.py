"""Pruebas de contrato, render QML y coreografía para la bienvenida y revelación del escritorio."""
import importlib.util
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

try:
    from PySide6.QtCore import QObject, QTimer, QUrl
    from PySide6.QtGui import QGuiApplication
    from PySide6.QtQuick import QQuickView
    HAS_QT = True
except ImportError:
    HAS_QT = False

ROOT = Path(__file__).resolve().parents[2]
SPLASH_QML = ROOT / "themes/lookandfeel/org.dylanos.crimson/contents/splash/Splash.qml"
KWIN_EFFECT_JS = ROOT / "themes/kwin/effects/dylanos-desktop-reveal/contents/code/main.js"
KWIN_EFFECT_META = ROOT / "themes/kwin/effects/dylanos-desktop-reveal/metadata.json"
SYNC_SCRIPT = ROOT / "scripts/dylanos-sync-welcome-wallpaper"

_stage_spec = importlib.util.spec_from_file_location("stage", ROOT / "scripts/stage.py")
stage_mod = importlib.util.module_from_spec(_stage_spec)
_stage_spec.loader.exec_module(stage_mod)


@unittest.skipUnless(HAS_QT, "Se requiere PySide6 para validar Splash.qml")
class WelcomeSplashQmlTest(unittest.TestCase):
    def _find_greeting_text(self, item):
        if item is None:
            return ""
        if item.objectName() == "greetingText":
            return str(item.property("text") or "")
        text_prop = item.property("text")
        if isinstance(text_prop, str) and text_prop.startswith("Bienvenido "):
            return text_prop
        for child in item.childItems():
            found = self._find_greeting_text(child)
            if found:
                return found
        return ""

    def test_splash_renders_user_face_greeting_and_blurred_desktop_wallpaper(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp) / "alex"
            state_dir = home / ".local/state/dylanos"
            home.mkdir(parents=True)
            state_dir.mkdir(parents=True)
            shutil.copy2(ROOT / "branding/logo.png", home / ".face")
            shutil.copy2(ROOT / "branding/wallpapers/dylanos-default.png",
                         state_dir / "desktop-wallpaper")

            old_home = os.environ.get("HOME")
            old_state = os.environ.get("XDG_STATE_HOME")
            os.environ["HOME"] = str(home)
            os.environ["XDG_STATE_HOME"] = str(home / ".local/state")
            try:
                app = QGuiApplication.instance() or QGuiApplication([])
                view = QQuickView()
                warnings = []
                view.engine().warnings.connect(
                    lambda ws: warnings.extend(w.toString() for w in ws)
                )
                view.setResizeMode(QQuickView.ResizeMode.SizeRootObjectToView)
                view.resize(1280, 800)
                view.setSource(QUrl.fromLocalFile(str(SPLASH_QML)))
                self.assertEqual(view.status(), QQuickView.Status.Ready, view.errors())
                view.rootObject().setProperty("resolvedUsername", "alex")
                view.show()

                result = {}

                def inspect():
                    root = view.rootObject()
                    result["username"] = root.property("realUsername")
                    result["has_avatar"] = root.property("hasAvatarImage")
                    result["greeting"] = self._find_greeting_text(root)
                    result["grab"] = view.grabWindow()
                    app.quit()

                QTimer.singleShot(350, inspect)
                app.exec()
                view.close()
            finally:
                if old_home is None:
                    os.environ.pop("HOME", None)
                else:
                    os.environ["HOME"] = old_home
                if old_state is None:
                    os.environ.pop("XDG_STATE_HOME", None)
                else:
                    os.environ["XDG_STATE_HOME"] = old_state

            self.assertEqual(warnings, [], f"Advertencias QML inesperadas: {warnings}")
            self.assertEqual(result["username"], "alex")
            self.assertTrue(result["has_avatar"])
            self.assertEqual(result["greeting"], "Bienvenido alex!")
            self.assertFalse(result["grab"].isNull())
            self.assertEqual((result["grab"].width(), result["grab"].height()), (1280, 800))

    def test_splash_source_includes_orbital_lights_and_blur(self):
        src = SPLASH_QML.read_text(encoding="utf-8")
        self.assertIn("MultiEffect", src)
        self.assertIn("blurEnabled: true", src)
        self.assertIn("RotationAnimator", src)
        self.assertIn("/.face", src)
        self.assertIn("Bienvenido ", src)
        self.assertNotIn("dylanos-lock", src)


class WelcomeWallpaperSyncTest(unittest.TestCase):
    def test_resolves_custom_desktop_wallpaper_and_rejects_lock_wallpaper(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            cfg = root / "config"
            state = root / "state"
            cfg.mkdir()
            custom_wp = root / "escritorio.png"
            lock_wp = root / "dylanos-lock.png"
            default_wp = root / "dylanos-default.png"
            custom_wp.write_bytes(b"png")
            lock_wp.write_bytes(b"png")
            default_wp.write_bytes(b"png")

            appletsrc = cfg / "plasma-org.kde.plasma.desktop-appletsrc"
            appletsrc.write_text(
                "[Containments][1][Wallpaper][org.kde.image][General]\n"
                f"Image=file://{custom_wp}\n",
                encoding="utf-8",
            )
            env = os.environ.copy()
            env["XDG_CONFIG_HOME"] = str(cfg)
            env["XDG_STATE_HOME"] = str(state)
            env["DYLANOS_DEFAULT_WALLPAPER"] = str(default_wp)

            subprocess.run(["/bin/sh", str(SYNC_SCRIPT)], env=env, check=True)
            link = state / "dylanos/desktop-wallpaper"
            self.assertTrue(link.is_symlink())
            self.assertEqual(link.resolve(), custom_wp.resolve())

            # Si apunta al fondo de bloqueo, debe ignorarse y caer al fondo del escritorio.
            appletsrc.write_text(
                "[Containments][1][Wallpaper][org.kde.image][General]\n"
                f"Image=file://{lock_wp}\n",
                encoding="utf-8",
            )
            subprocess.run(["/bin/sh", str(SYNC_SCRIPT)], env=env, check=True)
            self.assertEqual(link.resolve(), default_wp.resolve())


@unittest.skipUnless(shutil.which("node"), "Se requiere Node.js para ejecutar el efecto KWin")
class KWinDesktopRevealContractTest(unittest.TestCase):
    def _run_effect_scenario(self, scenario_js):
        script = r'''
const fs = require("node:fs");
const vm = require("node:vm");
const assert = require("node:assert/strict");

const code = fs.readFileSync(process.argv[1], "utf8");
const signals = {
  windowClosed: [],
  screenLockingChanged: [],
  configChanged: [],
};
let animSeq = 1;
const animatedCalls = [];
const cancelledAnims = [];
let animScale = 1;

const sandbox = {
  Date,
  Math,
  QEasingCurve: { OutCubic: "OutCubic" },
  Effect: { Opacity: "Opacity", Scale: "Scale", Translation: "Translation" },
  animationTime: (ms) => ms * animScale,
  animate: (spec) => {
    const id = animSeq++;
    animatedCalls.push({ id, spec });
    return id;
  },
  cancel: (id) => cancelledAnims.push(id),
  effect: {
    configChanged: { connect: (fn) => signals.configChanged.push(fn) },
  },
  effects: {
    hasActiveFullScreenEffect: false,
    stackingOrder: [],
    windowClosed: { connect: (fn) => signals.windowClosed.push(fn) },
    screenLockingChanged: { connect: (fn) => signals.screenLockingChanged.push(fn) },
  },
  setAnimScale: (v) => { animScale = v; },
  signals,
  animatedCalls,
  cancelledAnims,
  assert,
};

vm.createContext(sandbox);
vm.runInContext(code, sandbox);
vm.runInContext(process.argv[2], sandbox);
process.stdout.write(JSON.stringify({ animatedCalls, cancelledAnims }));
'''
        res = subprocess.run(
            ["node", "-e", script, str(KWIN_EFFECT_JS), scenario_js],
            capture_output=True, text=True, check=True,
        )
        return json.loads(res.stdout)

    def test_metadata_is_valid_kwin_effect(self):
        meta = json.loads(KWIN_EFFECT_META.read_text(encoding="utf-8"))
        self.assertEqual(meta["KPackageStructure"], "KWin/Effect")
        self.assertEqual(meta["KPlugin"]["Id"], "dylanos-desktop-reveal")
        self.assertTrue(meta["KPlugin"]["EnabledByDefault"])

    def test_choreography_reveals_wallpaper_then_simultaneous_docks(self):
        data = self._run_effect_scenario(r'''
const screen = { geometry: { x: 0, y: 0, width: 1920, height: 1080 } };
const desktopWin = { id: "desktop", visible: true, desktopWindow: true, dock: false, screen, geometry: screen.geometry };
const topDock = { id: "top", visible: true, desktopWindow: false, dock: true, screen, geometry: { x: 0, y: 0, width: 1920, height: 36 } };
const bottomDock = { id: "bottom", visible: true, desktopWindow: false, dock: true, screen, geometry: { x: 400, y: 962, width: 1120, height: 118 } };
effects.stackingOrder = [desktopWin, topDock, bottomDock];
signals.windowClosed.forEach((fn) => fn({ windowClass: "ksplashqml ksplashqml" }));
''')
        calls = data["animatedCalls"]
        desktop_calls = [c for c in calls if c["spec"]["window"]["id"] == "desktop"]
        top_slide = [c for c in calls if c["spec"]["window"]["id"] == "top" and any(a.get("delay") for a in c["spec"]["animations"])]
        bottom_slide = [c for c in calls if c["spec"]["window"]["id"] == "bottom" and any(a.get("delay") for a in c["spec"]["animations"])]

        self.assertEqual(len(desktop_calls), 1)
        self.assertEqual(len(top_slide), 1)
        self.assertEqual(len(bottom_slide), 1)

        # Barra superior: de arriba a abajo (dy negativo -> 0).
        top_trans = [a for a in top_slide[0]["spec"]["animations"] if a["type"] == "Translation"][0]
        self.assertLess(top_trans["from"]["value2"], 0)
        self.assertEqual(top_trans["to"]["value2"], 0)

        # Barra inferior: de abajo a arriba (dy positivo -> 0) al mismo tiempo que el dock superior.
        bottom_trans = [a for a in bottom_slide[0]["spec"]["animations"] if a["type"] == "Translation"][0]
        self.assertGreater(bottom_trans["from"]["value2"], 0)
        self.assertEqual(bottom_trans["to"]["value2"], 0)
        self.assertEqual(top_trans["delay"], bottom_trans["delay"])

    def test_wake_signal_triggers_reveal_and_respects_fullscreen_guard(self):
        data = self._run_effect_scenario(r'''
const screen = { geometry: { x: 0, y: 0, width: 1280, height: 800 } };
const desktopWin = { id: "desktop", visible: true, desktopWindow: true, dock: false, screen, geometry: screen.geometry };
const fsApp = { id: "game", visible: true, desktopWindow: false, dock: false, fullScreen: true, normalWindow: true, screen, geometry: screen.geometry };
effects.stackingOrder = [desktopWin, fsApp];
signals.configChanged.forEach((fn) => fn());
assert.equal(animatedCalls.length, 0);
fsApp.fullScreen = false;
signals.configChanged.forEach((fn) => fn());
assert.ok(animatedCalls.length > 0);
const countAfterFirst = animatedCalls.length;
// Una segunda señal inmediata dentro del cooldown de 700 ms no duplica.
signals.screenLockingChanged.forEach((fn) => fn(false));
assert.equal(animatedCalls.length, countAfterFirst);
''')
        self.assertGreater(len(data["animatedCalls"]), 0)


class StagingAndBuildIntegrationTest(unittest.TestCase):
    def test_staging_installs_welcome_and_reveal_artifacts(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "stage"
            stage_mod.stage(root)

            self.assertTrue((root / "usr/share/kwin/effects/dylanos-desktop-reveal/metadata.json").is_file())
            self.assertTrue((root / "usr/share/kwin/effects/dylanos-desktop-reveal/contents/code/main.js").is_file())
            self.assertTrue((root / "usr/lib/dylanos/dylanos-sync-welcome-wallpaper").is_file())
            self.assertTrue((root / "etc/xdg/plasma-workspace/env/dylanos-welcome-env.sh").is_file())
            autostart = root / "etc/xdg/autostart/org.dylanos.session-reveal.desktop"
            self.assertTrue(autostart.is_file())
            self.assertIn("Exec=/usr/bin/dylanos-reveal-daemon", autostart.read_text(encoding="utf-8"))
            kwinrc = (root / "etc/skel/.config/kwinrc").read_text(encoding="utf-8")
            self.assertIn("dylanos-desktop-revealEnabled=true", kwinrc)

    def test_build_script_builds_and_tests_session_reveal(self):
        build_sh = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        self.assertIn("dylanos-session-reveal", build_sh)
        self.assertIn("ctest --test-dir /tmp/dylanos-src/dylanos-session-reveal/build", build_sh)


if __name__ == "__main__":
    unittest.main()
