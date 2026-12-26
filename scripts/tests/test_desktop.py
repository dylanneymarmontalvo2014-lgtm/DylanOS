"""Exercise the initial Plasma layout using its scripting object contract."""
from pathlib import Path
import shutil
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]
LAYOUT = ROOT / 'themes/lookandfeel/org.dylanos.crimson/contents/layouts/org.kde.plasma.desktop-layout.js'


@unittest.skipUnless(shutil.which('node'), 'Node.js needed to execute the Plasma layout')
class DesktopLayoutTest(unittest.TestCase):
    def test_orbit_islands_dock_wallpaper_and_clock(self):
        result = subprocess.run(['node', '-e', r'''
const vm = require('node:vm');
const fs = require('node:fs');
const assert = require('node:assert/strict');
let nextId = 1;
function run(globals, geometries) {
  const panels = [];
  const byId = {};
  function containment(screenId) {
    const c = {id: nextId++, screen: screenId, settings: {}, widgets: [],
      writeConfig(k,v) {this.settings[k]=v;}, readConfig(k) {return this.settings[k];},
      addWidget(type,x,y,width,height) {const w=containment(screenId); w.type=type; w.geometry=[x,y,width,height];
        if (type === 'org.kde.plasma.systemtray') {
          const inner = containment(screenId);
          inner.settings.extraItems = 'org.kde.plasma.volume,org.kde.plasma.brightness,org.kde.plasma.clipboard';
          inner.order = [];
          inner.writeConfig = function(k,v) {this.settings[k]=v; this.order.push(k);};
          byId[inner.id] = inner; w.inner = inner; w.settings.SystrayContainmentId = inner.id;
        }
        this.widgets.push(w); return w;}};
    return c;
  }
  const screens = [containment(0), containment(1)];
  globals.Panel = function() {const p=containment(0); panels.push(p); return p;};
  if (geometries) globals.screenGeometry = (id) => geometries[id];
  globals.desktopById = (id) => byId[id];
  globals.desktops = () => screens;
  const context = vm.createContext(globals);
  vm.runInContext(fs.readFileSync(process.argv[1], 'utf8'), context);
  return {panels, screens, context};
}
const {panels, screens} = run({gridUnit: 18}, {0: {x: 0, y: 0, width: 1280, height: 800},
                                               1: {x: 0, y: 0, width: 1280, height: 800}});
for (const s of screens) assert.equal(s.settings.Image, 'file:///usr/share/wallpapers/DylanOS/DylanOS-Dark.png');
// Un único panel superior continuo, con el reloj entre dos separadores.
const top = panels.filter(p => p.location === 'top');
const bottom = panels.filter(p => p.location === 'bottom');
assert.equal(top.length, 1);
assert.equal(bottom.length, 1);
assert.equal(top[0].floating, false);
assert.equal(top[0].lengthMode, 'fill');
assert.equal(top[0].hiding, 'letwindowscover');
assert.equal(top[0].height, 42);
assert.deepEqual(top[0].widgets.map(w => w.type), [
  'org.kde.plasma.kicker', 'com.dylanos.activeapp',
  'org.kde.plasma.panelspacer', 'com.dylanos.topclock',
  'org.kde.plasma.panelspacer', 'org.kde.plasma.networkmanagement',
  'org.kde.plasma.bluetooth', 'org.kde.plasma.battery',
  'com.dylanos.controlcenter', 'org.kde.plasma.volume',
  'org.kde.plasma.notifications', 'org.kde.plasma.systemtray']);
assert.equal(top[0].widgets[0].settings.icon, 'distributor-logo-dylanos');
assert(!top[0].widgets.some(w => w.type === 'org.kde.plasma.pager' || w.type === 'com.dylanos.isla'));
// Dock inferior: flotante, centrado, ajustado a su contenido y con autoocultado.
const dock = bottom[0];
assert.equal(dock.alignment, 'center');
assert.equal(dock.lengthMode, 'fit');
assert.equal(dock.floating, true);
assert.equal(dock.hiding, 'dodgewindows');
assert.equal(dock.height, 120);
assert.deepEqual(dock.widgets.map(w => w.type), ['com.dylanos.dock']);
assert.equal(dock.widgets[0].settings.profile, 'crimson');
// La bandeja esconde los controles ya presentes arriba; escribe
// hiddenItems antes que extraItems, porque solo relee al cambiar extraItems.
const inner = top[0].widgets.find(w => w.type === 'org.kde.plasma.systemtray').inner;
assert.equal(inner.settings.extraItems, 'org.kde.plasma.brightness,org.kde.plasma.clipboard');
assert(inner.settings.hiddenItems.includes('org.kde.plasma.volume'));
assert(inner.settings.hiddenItems.includes('org.kde.plasma.brightness'));
assert(inner.order.indexOf('hiddenItems') < inner.order.lastIndexOf('extraItems'));
// El reloj Órbita va a la derecha del primer escritorio, dentro de la pantalla.
assert.equal(screens[1].widgets.length, 0);
assert.equal(screens[0].widgets.length, 1);
const orbita = screens[0].widgets[0];
assert.equal(orbita.type, 'com.dylanos.desktop-shortcuts');
const [x, y, w, h] = orbita.geometry;
assert(x >= 0 && x + w < 640, 'los accesos deben ir a la izquierda: ' + orbita.geometry);
// Los accesos comienzan bajo la barra superior.
assert(y >= 42 && y + h <= 800 - 124, 'los accesos chocan con la barra o el dock: ' + orbita.geometry);
assert(screens[0].settings['ItemGeometries-1280x800'].startsWith('Applet-' + orbita.id + ':'));
// Sin geometría de pantalla no se añaden los accesos y el script no falla.
const fallback = run({gridUnit: 18});
for (const s of fallback.screens) assert.equal(s.widgets.length, 0);
// Sin gridUnit disponible el script no debe fallar.
const sinUnidad = run({}, {});
assert.equal(sinUnidad.panels.length, 2);
for (const s of sinUnidad.screens) assert.equal(s.widgets.length, 0);
''', str(LAYOUT)], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
