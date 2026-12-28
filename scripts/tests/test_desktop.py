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
// 1280x800: escala 2/3 de la referencia; la barra no baja de 20 px.
assert.equal(top[0].height, 20);
assert.deepEqual(top[0].widgets.map(w => w.type), [
  'org.kde.plasma.panelspacer',
  'org.kde.plasma.kicker', 'com.dylanos.activeapp',
  'org.kde.plasma.panelspacer', 'com.dylanos.topclock',
  'org.kde.plasma.panelspacer', 'org.kde.plasma.systemtray',
  'org.kde.plasma.battery', 'org.kde.plasma.bluetooth',
  'org.kde.plasma.networkmanagement', 'org.kde.plasma.volume',
  'org.kde.plasma.notifications', 'com.dylanos.controlcenter',
  'org.kde.plasma.panelspacer']);
// Separadores fijos de 2 px en los extremos (+4 px de espaciado de Plasma):
// la barra de 26 px no admite relleno lateral del tema.
for (const i of [0, 13]) {
  assert.equal(top[0].widgets[i].settings.expanding, false);
  assert.equal(top[0].widgets[i].settings.length, 2);
}
assert.equal(top[0].widgets[1].settings.icon, 'distributor-logo-dylanos');
assert(!top[0].widgets.some(w => w.type === 'org.kde.plasma.pager' || w.type === 'com.dylanos.isla'));
// Dock inferior: flotante, centrado, ajustado a su contenido y con autoocultado.
const dock = bottom[0];
assert.equal(dock.alignment, 'center');
assert.equal(dock.lengthMode, 'fit');
assert.equal(dock.floating, true);
assert.equal(dock.hiding, 'dodgewindows');
assert.equal(dock.height, Math.round(112 * 1280 / 1920));
assert.deepEqual(dock.widgets.map(w => w.type), ['com.dylanos.dock']);
assert.equal(dock.widgets[0].settings.profile, 'crimson');
// La bandeja esconde los controles ya presentes arriba; escribe
// hiddenItems antes que extraItems, porque solo relee al cambiar extraItems.
const inner = top[0].widgets[6].inner;
// Sin applets extra: la referencia no tiene flecha de elementos ocultos.
assert.equal(inner.settings.extraItems, '');
assert(inner.settings.hiddenItems.includes('org.kde.plasma.volume'));
assert(!inner.settings.hiddenItems.includes('org.kde.plasma.brightness'));
assert(inner.order.indexOf('hiddenItems') < inner.order.lastIndexOf('extraItems'));
// El layout no pone accesos en el escritorio: el script de usuario decide
// entre sesión live y sistema instalado al iniciar Plasma.
assert.equal(screens[1].widgets.length, 0);
// A la resolución de la referencia los paneles miden exactamente lo del render.
const ref = run({gridUnit: 18}, {0: {x: 0, y: 0, width: 1920, height: 1080},
                                 1: {x: 0, y: 0, width: 1920, height: 1080}});
assert.equal(ref.panels.find(p => p.location === 'top').height, 26);
assert.equal(ref.panels.find(p => p.location === 'bottom').height, 112);
assert.equal(screens[0].widgets.length, 0);
assert(!screens[0].settings['ItemGeometries-1280x800']);
// Sin geometría de pantalla no se añaden los accesos y el script no falla.
const fallback = run({gridUnit: 18});
for (const s of fallback.screens) assert.equal(s.widgets.length, 0);
// Sin gridUnit disponible el script no debe fallar.
const sinUnidad = run({}, {});
assert.equal(sinUnidad.panels.length, 2);
for (const s of sinUnidad.screens) assert.equal(s.widgets.length, 0);
''', str(LAYOUT)], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
