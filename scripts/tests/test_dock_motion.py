"""Contratos numéricos de la magnificación del dock sin servidor Plasma."""
import json
import shutil
import subprocess
import unittest
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MOTION = ROOT / "apps/com.dylanos.dock/contents/ui/DockMotion.js"


@unittest.skipUnless(shutil.which("node"), "Se necesita Node para probar la curva")
class DockMotionTest(unittest.TestCase):
    def run_motion(self, expression):
        script = r"""
const fs=require('node:fs'),vm=require('node:vm');
const source=fs.readFileSync(process.argv[1],'utf8').replace(/^\.pragma library\s*/,'');
const context=vm.createContext({});
vm.runInContext(source,context);
process.stdout.write(JSON.stringify(vm.runInContext(process.argv[2],context)));
"""
        result = subprocess.run(["node", "-e", script, str(MOTION), expression],
                                capture_output=True, text=True, check=True)
        return json.loads(result.stdout)

    def test_center_neighbor_and_outside(self):
        data = self.run_motion("[influence(100,100,64,1), influence(100,164,64,1), influence(100,300,64,1)]")
        self.assertAlmostEqual(data[0], 1)
        self.assertAlmostEqual(data[1], 0.25)
        self.assertAlmostEqual(data[2], 0)

    def test_motion_disabled_and_invalid_geometry(self):
        data = self.run_motion("[influence(0,0,90,0), influence(0,0,0,1), influence(0,0,90,-1)]")
        self.assertEqual(data, [0, 0, 0])

    def test_cells_never_collide_even_with_large_zoom(self):
        result = self.run_motion("""(() => {
            let minimumGap=Infinity
            for(const base of [24,48,62,96]){
                for(const hover of [base,84,90,140].filter(v=>v>=base)){
                    const slot=slotWidth(base,hover)
                    for(let step=0;step<=100;step++){
                        const x=slot*step/100
                        const a=base+(hover-base)*influence(x,0,slot,1)
                        const b=base+(hover-base)*influence(x,slot,slot,1)
                        minimumGap=Math.min(minimumGap,slot-(a+b)/2)
                    }
                }
            }
            return minimumGap
        })()""")
        self.assertGreater(result, 0)

class DockStagingTest(unittest.TestCase):
    def test_dock_components_ship_in_plasma_payload(self):
        from scripts.stage import stage
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            stage(root)
            dock = root / "usr/share/plasma/plasmoids/com.dylanos.dock"
            for name in ("main.qml", "DockTrack.qml", "DockSurface.qml", "DockIcon.qml", "DockMotion.js", "DockTrashItem.qml"):
                self.assertTrue((dock / "contents/ui" / name).is_file(), name)
            self.assertTrue((dock / "contents/config/main.xml").is_file())
            layout = root / "usr/share/plasma/look-and-feel/org.dylanos.crimson/contents/layouts/org.kde.plasma.desktop-layout.js"
            self.assertIn('dock.addWidget("com.dylanos.dock")', layout.read_text())
            self.assertIn('dock.height = 120;', layout.read_text())
