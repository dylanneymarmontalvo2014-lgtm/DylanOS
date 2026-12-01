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
for (const s of screens) assert.equal(s.settings.Image, 'file:///usr/share/wallpapers/DylanOS/dylanos-default.png');
// Arriba, islas sueltas: el botón del menú, la isla del centro y un círculo
// por botón a la derecha. Todas flotan y esquivan las ventanas, porque KWin
// apila uno debajo de otro los paneles de un mismo borde que reservan espacio.
const top = panels.filter(p => p.location === 'top');
const bottom = panels.filter(p => p.location === 'bottom');
assert.equal(top.length, 7);
assert.equal(bottom.length, 1);
for (const p of top) {
  assert.equal(p.floating, true);
  assert.equal(p.hiding, 'dodgewindows');
  assert.equal(p.height, 48);
  assert.equal(p.widgets.length, 1);
  assert(!p.widgets.some(w => w.type === 'org.kde.plasma.pager'));
}
assert.equal(top[0].alignment, 'left');
assert.equal(top[0].widgets[0].type, 'org.kde.plasma.kickoff');
assert.equal(top[0].widgets[0].settings.icon, 'distributor-logo-dylanos');
assert.equal(top[1].alignment, 'center');
assert.equal(top[1].lengthMode, 'fit');
assert.equal(top[1].widgets[0].type, 'com.dylanos.isla');
const right = top.slice(2);
assert.deepEqual(right.map(p => p.widgets[0].type), [
  'com.dylanos.controlcenter', 'org.kde.plasma.battery', 'org.kde.plasma.volume',
  'org.kde.plasma.networkmanagement', 'com.dylanos.search']);
// Los círculos tienen largo fijo y desplazamiento: Plasma ignora el
// desplazamiento de los paneles «ajustar al contenido».
right.forEach((p, i) => {
  assert.equal(p.alignment, 'right');
  assert.equal(p.lengthMode, 'custom');
  assert.equal(p.length, 68);
  assert.equal(p.minimumLength, 68);
  assert.equal(p.maximumLength, 68);
  assert.equal(p.offset, i * 60);
});
assert(!top.some(p => p.widgets.some(w => w.type === 'com.dylanos.activeapp' || w.type === 'org.kde.plasma.appmenu')));
// Dock inferior: flotante, centrado, ajustado a su contenido y con autoocultado.
const dock = bottom[0];
assert.equal(dock.alignment, 'center');
assert.equal(dock.lengthMode, 'fit');
assert.equal(dock.floating, true);
assert.equal(dock.hiding, 'dodgewindows');
assert.deepEqual(dock.widgets.map(w => w.type), ['com.dylanos.dock', 'org.kde.plasma.trash', 'org.kde.plasma.systemtray']);
// La bandeja esconde lo que ya tiene su círculo arriba y lo demás; escribe
// hiddenItems antes que extraItems, porque solo relee al cambiar extraItems.
const inner = dock.widgets[2].inner;
assert.equal(inner.settings.extraItems, 'org.kde.plasma.brightness,org.kde.plasma.clipboard');
assert(inner.settings.hiddenItems.includes('org.kde.plasma.volume'));
assert(inner.settings.hiddenItems.includes('org.kde.plasma.brightness'));
assert(inner.order.indexOf('hiddenItems') < inner.order.lastIndexOf('extraItems'));
// El reloj Órbita va a la derecha del primer escritorio, dentro de la pantalla.
assert.equal(screens[1].widgets.length, 0);
assert.equal(screens[0].widgets.length, 1);
const orbita = screens[0].widgets[0];
assert.equal(orbita.type, 'com.dylanos.orbita');
const [x, y, w, h] = orbita.geometry;
assert(x > 640 && x + w <= 1280, 'el reloj debe ir a la derecha: ' + orbita.geometry);
assert(y >= 48 && y + h <= 800 - 118, 'el reloj choca con las islas o el dock: ' + orbita.geometry);
assert(screens[0].settings['ItemGeometries-1280x800'].startsWith('Applet-' + orbita.id + ':'));
// Sin geometría de pantalla no se añade el reloj y el script no falla.
const fallback = run({gridUnit: 18});
for (const s of fallback.screens) assert.equal(s.widgets.length, 0);
// Sin gridUnit disponible el script no debe fallar.
const sinUnidad = run({}, {});
assert.equal(sinUnidad.panels.length, 8);
for (const s of sinUnidad.screens) assert.equal(s.widgets.length, 0);
''', str(LAYOUT)], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
