import type { ShortcutCategory } from './types'

// `query` apunta a la acción en kglobalshortcutsrc: Welcome lee el valor ACTUAL
// del usuario. `fallback` es el valor documentado y solo se muestra (marcado
// como «predeterminado») si el archivo no trae esa acción. Los atajos de
// Explorer son internos de la app y salen de apps/dylanos-explorer/qml/Main.qml.
const E = 'apps/dylanos-explorer/qml/Main.qml'

export const shortcutCategories: ShortcutCategory[] = [
  {
    id: 'system', title: 'Sistema', icon: 'command', description: 'Sesión, búsqueda y estado del equipo.',
    items: [
      { action: 'Abrir DylanOS Spotlight', query: 'org.dylanos.spotlight.desktop|_launch', fallback: ['Ctrl', 'Space'] },
      { action: 'Abrir DylanOS Process', query: 'org.dylanos.process.desktop|_launch', fallback: ['Meta', 'Esc'] },
      { action: 'Bloquear la sesión', query: 'ksmserver|Lock Session', fallback: ['Meta', 'L'] },
      { action: 'Cerrar sesión', query: 'ksmserver|Log Out', fallback: ['Ctrl', 'Alt', 'Del'] },
      { action: 'Captura de pantalla (Spectacle)', query: 'org.kde.spectacle.desktop|_launch', fallback: ['Print'] },
    ],
  },
  {
    id: 'windows', title: 'Ventanas', icon: 'layers', description: 'Organiza y cambia entre ventanas abiertas.',
    items: [
      { action: 'Cambiar entre ventanas', query: 'kwin|Walk Through Windows', fallback: ['Alt', 'Tab'] },
      { action: 'Cerrar la ventana activa', query: 'kwin|Window Close', fallback: ['Alt', 'F4'] },
      { action: 'Maximizar la ventana', query: 'kwin|Window Maximize', fallback: ['Meta', 'PgUp'] },
      { action: 'Minimizar la ventana', query: 'kwin|Window Minimize', fallback: ['Meta', 'PgDown'] },
      { action: 'Ajustar a la mitad izquierda', query: 'kwin|Window Quick Tile Left', fallback: ['Meta', 'Left'] },
      { action: 'Ajustar a la mitad derecha', query: 'kwin|Window Quick Tile Right', fallback: ['Meta', 'Right'] },
      { action: 'Cerrar a la fuerza una ventana', query: 'kwin|Kill Window', fallback: ['Ctrl', 'Alt', 'Esc'] },
    ],
  },
  {
    id: 'navigation', title: 'Navegación', icon: 'folder', description: 'Moverte por carpetas en DylanOS Explorer.',
    items: [
      { action: 'Atrás', context: 'Explorer', reference: E, fallback: ['Alt', 'Left'] },
      { action: 'Adelante', context: 'Explorer', reference: E, fallback: ['Alt', 'Right'] },
      { action: 'Subir a la carpeta superior', context: 'Explorer', reference: E, fallback: ['Alt', 'Up'] },
      { action: 'Ir a la carpeta personal', context: 'Explorer', reference: E, fallback: ['Alt', 'Home'] },
      { action: 'Buscar en la carpeta', context: 'Explorer', reference: E, fallback: ['Ctrl', 'F'] },
      { action: 'Mostrar u ocultar archivos ocultos', context: 'Explorer', reference: E, fallback: ['Ctrl', 'H'] },
      { action: 'Recargar la carpeta', context: 'Explorer', reference: E, fallback: ['F5'] },
    ],
  },
  {
    id: 'desktop', title: 'Escritorio', icon: 'monitor', description: 'Vista general y escritorios virtuales.',
    items: [
      { action: 'Mostrar el escritorio', query: 'kwin|Show Desktop', fallback: ['Meta', 'D'] },
      { action: 'Vista general de ventanas', query: 'kwin|Overview', fallback: ['Meta', 'W'] },
      { action: 'Ir al escritorio 1', query: 'kwin|Switch to Desktop 1', fallback: ['Ctrl', 'F1'] },
      { action: 'Ir al escritorio 2', query: 'kwin|Switch to Desktop 2', fallback: ['Ctrl', 'F2'] },
    ],
  },
  {
    id: 'apps', title: 'Aplicaciones', icon: 'grid', description: 'Trabajar con archivos en Explorer.',
    items: [
      { action: 'Renombrar la selección', context: 'Explorer', reference: E, fallback: ['F2'] },
      { action: 'Nueva carpeta', context: 'Explorer', reference: E, fallback: ['Ctrl', 'Shift', 'N'] },
      { action: 'Deshacer la última operación', context: 'Explorer', reference: E, fallback: ['Ctrl', 'Z'] },
      { action: 'Copiar / cortar / pegar', context: 'Explorer', reference: E, fallback: ['Ctrl', 'C'] },
      { action: 'Mover a la papelera', context: 'Explorer', reference: E, fallback: ['Del'] },
      { action: 'Borrar definitivamente', context: 'Explorer', reference: E, fallback: ['Shift', 'Del'] },
    ],
  },
]

/** kglobalshortcutsrc usa nombres de Qt (Space, Del, PgUp…); la guía los muestra en español. */
const labels: Record<string, string> = {
  Space: 'Espacio', Shift: 'Mayús', Del: 'Supr', Ins: 'Ins', PgUp: 'RePág', PgDown: 'AvPág',
  Left: '←', Right: '→', Up: '↑', Down: '↓', Home: 'Inicio', End: 'Fin', Print: 'Impr Pant',
  Return: 'Intro', Esc: 'Esc',
}
export const keyLabel = (k: string) => labels[k] ?? k
