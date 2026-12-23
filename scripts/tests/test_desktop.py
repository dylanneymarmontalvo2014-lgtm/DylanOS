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
// Arriba, tres islas sueltas: el botón del menú, la isla del centro y una
// píldora a la derecha. Todas flotan y esquivan las ventanas, porque KWin
// apila uno debajo de otro los paneles de un mismo borde que reservan espacio.
// Son solo tres porque Plasma resta al escritorio 64 px por cada isla.
const top = panels.filter(p => p.location === 'top');
const bottom = panels.filter(p => p.location === 'bottom');
assert.equal(top.length, 3);
assert.equal(bottom.length, 1);
for (const p of top) {
  assert.equal(p.floating, true);
  assert.equal(p.hiding, 'dodgewindows');
  assert.equal(p.height, 48);
  assert(!p.widgets.some(w => w.type === 'org.kde.plasma.pager'));
}
// El botón del menú es un círculo de largo fijo.
assert.equal(top[0].alignment, 'left');
assert.equal(top[0].lengthMode, 'custom');
assert.equal(top[0].length, 68);
assert.equal(top[0].minimumLength, 68);
assert.equal(top[0].maximumLength, 68);
assert.equal(top[0].widgets.length, 1);
assert.equal(top[0].widgets[0].type, 'org.kde.plasma.kickoff');
assert.equal(top[0].widgets[0].settings.icon, 'distributor-logo-dylanos');
assert.equal(top[1].alignment, 'center');
assert.equal(top[1].lengthMode, 'fit');
assert.deepEqual(top[1].widgets.map(w => w.type), ['com.dylanos.isla']);
// La píldora de la derecha junta los botones, en orden.
assert.equal(top[2].alignment, 'right');
assert.equal(top[2].lengthMode, 'fit');
assert.deepEqual(top[2].widgets.map(w => w.type), [
  'com.dylanos.search', 'org.kde.plasma.networkmanagement', 'org.kde.plasma.volume',
  'org.kde.plasma.battery', 'com.dylanos.controlcenter']);
assert(!top.some(p => p.widgets.some(w => w.type === 'com.dylanos.activeapp' || w.type === 'org.kde.plasma.appmenu')));
// Dock inferior: flotante, centrado, ajustado a su contenido y con autoocultado.
const dock = bottom[0];
assert.equal(dock.alignment, 'center');
assert.equal(dock.lengthMode, 'fit');
assert.equal(dock.floating, true);
assert.equal(dock.hiding, 'dodgewindows');
assert.deepEqual(dock.widgets.map(w => w.type), ['com.dylanos.dock', 'org.kde.plasma.trash', 'org.kde.plasma.systemtray']);
// La bandeja esconde lo que ya está en la píldora de arriba y lo demás; escribe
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
assert.equal(orbita.type, 'com.dylanos.desktop-shortcuts');
const [x, y, w, h] = orbita.geometry;
assert(x >= 0 && x + w < 640, 'los accesos deben ir a la izquierda: ' + orbita.geometry);
// Plasma no deja widgets en los 3 × 64 px que reserva para las islas.
assert(y >= 192 && y + h <= 800 - 124, 'el reloj choca con las islas o el dock: ' + orbita.geometry);
assert(screens[0].settings['ItemGeometries-1280x800'].startsWith('Applet-' + orbita.id + ':'));
// Sin geometría de pantalla no se añade el reloj y el script no falla.
const fallback = run({gridUnit: 18});
for (const s of fallback.screens) assert.equal(s.widgets.length, 0);
// Sin gridUnit disponible el script no debe fallar.
const sinUnidad = run({}, {});
assert.equal(sinUnidad.panels.length, 4);
for (const s of sinUnidad.screens) assert.equal(s.widgets.length, 0);
''', str(LAYOUT)], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
