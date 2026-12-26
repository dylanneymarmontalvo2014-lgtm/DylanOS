import type { AppNotes } from './types'

// Notas editoriales por entrada .desktop. Welcome solo muestra las apps que el
// núcleo Rust encuentra instaladas, y toma de ahí nombre, icono y comando.
// Fuente: docs/guia-de-uso.md, scripts/stage.py y los README de cada app.
export const appNotes: AppNotes[] = [
  {
    id: 'org.dylanos.explorer', category: 'Archivos', bundledIcon: 'icons/explorer.svg', inDock: true,
    mainFunction: 'Navegar, copiar, mover, renombrar y enviar a la papelera con operaciones reales y deshacer.',
    tip: 'Pulsa F2 para renombrar y Ctrl+Z para deshacer la última operación.',
  },
  {
    id: 'org.dylanos.configuration', category: 'Sistema', bundledIcon: 'icons/configuration.svg', inDock: true,
    mainFunction: '20 secciones: red, sonido, pantalla, energía, cuentas, Crimson Glass, Gaming, IoT y más.',
    tip: 'Abre una sección directamente: dylanos-configuration --page sound.',
  },
  {
    id: 'org.dylanos.store', category: 'Software', bundledIcon: 'icons/store.svg', inDock: true,
    mainFunction: 'Buscar, instalar, actualizar y desinstalar software con PackageKit, AppStream y Flatpak.',
    tip: 'Revisa las actualizaciones pendientes con dylanos-store --mode Update.',
  },
  {
    id: 'dylanos-app-center', category: 'Software', bundledIcon: 'icons/app-center.png', inDock: true,
    mainFunction: 'Enumerar, filtrar por nombre y abrir cualquier app registrada en el sistema.',
    tip: 'Empieza a escribir en cuanto se abra: el filtro busca en nombre y descripción.',
  },
  {
    id: 'org.dylanos.spotlight', category: 'Productividad', glyph: 'search',
    mainFunction: 'Lanzar apps, abrir carpetas de proyecto en Explorer, hacer cálculos sencillos y buscar en la web.',
    tip: 'Ctrl+Espacio la abre desde cualquier lugar; Escape la cierra.',
  },
  {
    id: 'org.dylanos.console', category: 'Desarrollo', bundledIcon: 'icons/console.svg', inDock: true,
    mainFunction: 'Terminal basada en Kitty con paleta Crimson y recomendaciones fantasma desde tu historial.',
    tip: 'Acepta la sugerencia gris con Tab o flecha derecha. Prueba también neofetch.',
  },
  {
    id: 'org.dylanos.process', category: 'Sistema', bundledIcon: 'icons/process.svg',
    mainFunction: 'Ver CPU, memoria y procesos con datos reales de /proc; enviar señales con confirmación previa.',
    tip: 'Meta+Esc lo abre al instante cuando una ventana deja de responder.',
  },
  {
    id: 'org.dylanos.calculator', category: 'Utilidades', bundledIcon: 'icons/calculator.svg', inDock: true,
    mainFunction: 'Cálculos rápidos en una ventana nativa con controles integrados.',
    tip: 'Para una operación puntual, escríbela directamente en Spotlight.',
  },
  {
    id: 'org.dylanos.widgets', category: 'Escritorio', bundledIcon: 'icons/widgets.svg',
    mainFunction: 'Galería con los 20 widgets del escritorio: reloj, calendario, recursos, notas, pomodoro y más.',
    tip: 'Un widget sin dato real se oculta en lugar de mostrar valores inventados.',
  },
  {
    id: 'org.dylanos.browser', category: 'Internet', glyph: 'globe', inDock: true,
    mainFunction: 'El navegador propio de DylanOS, basado en Zen/Gecko.',
    tip: 'Mientras sigue en desarrollo, Firefox ESR continúa como navegador predeterminado.',
  },
  {
    id: 'firefox-esr', category: 'Internet', glyph: 'globe', thirdParty: true, inDock: true,
    mainFunction: 'Navegar por la web; abre los enlaces del sistema y las búsquedas de Spotlight.',
    tip: 'Es el navegador predeterminado mientras DylanOS Browser sigue en desarrollo.',
  },
  {
    id: 'com.microsoft.VSCode', category: 'Desarrollo', glyph: 'code', thirdParty: true, inDock: true,
    mainFunction: 'Editor de código del sistema, desde el repositorio oficial de Microsoft.',
    tip: 'Abre la carpeta actual desde la terminal con: code .',
  },
]
