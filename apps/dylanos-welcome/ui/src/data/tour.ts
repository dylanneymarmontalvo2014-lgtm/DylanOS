import type { TourTopic } from './types'

// Contenido de docs/guia-de-uso.md, del layout themes/lookandfeel/org.dylanos.crimson
// y de configs/plasma/skel.
export const tourTopics: TourTopic[] = [
  {
    id: 'desktop',
    title: 'Escritorio',
    icon: 'monitor',
    lead: 'KDE Plasma 6 con el estilo Crimson: una barra superior tipo menú, un dock flotante de vidrio y un escritorio limpio, sin widgets impuestos.',
    points: [
      'La barra superior muestra el nombre completo de la app activa, su menú global, la bandeja, la búsqueda, el Centro de Control y el reloj.',
      'El dock agranda el icono bajo el puntero y sus vecinos; la papelera vive a la derecha del separador y se abre en Explorer.',
      'La barra superior se oculta sola cuando una ventana entra en pantalla completa real.',
      'Añade widgets cuando quieras desde la Galería de Widgets.',
    ],
    howTo: { label: 'Galería de widgets', command: 'dylanos-widgets' },
  },
  {
    id: 'menu',
    title: 'Menú de aplicaciones',
    icon: 'menu',
    lead: 'Tres formas de abrir lo que necesitas: el lanzador de la barra superior, App Center a pantalla completa y la búsqueda rápida Spotlight.',
    points: [
      'El lanzador de la esquina superior izquierda agrupa las apps por categoría.',
      'App Center enumera todas las apps instaladas, las filtra por nombre y las abre al momento.',
      'Spotlight busca apps y proyectos, resuelve cálculos sencillos y ofrece una búsqueda web.',
      'Escape cierra Spotlight sin perder lo que estabas haciendo.',
    ],
    howTo: { label: 'Abrir Spotlight', keys: ['Ctrl', 'Espacio'] },
  },
  {
    id: 'control',
    title: 'Centro de control',
    icon: 'sliders',
    lead: 'Todo lo cotidiano en un solo panel junto al reloj: conexión, sonido, brillo, apariencia y notificaciones.',
    points: [
      'Wi-Fi y Bluetooth cuando sus servicios están disponibles.',
      'Brillo, volumen de salida y volumen o silencio del micrófono.',
      'No molestar, notificaciones reales de Plasma y reproducción de música por MPRIS.',
      'Cambio entre modo oscuro y claro, y perfiles Gaming e IoT con acceso directo a Configuration.',
    ],
    howTo: { label: 'Icono junto al reloj, arriba a la derecha' },
  },
  {
    id: 'files',
    title: 'Administrador de archivos',
    icon: 'folder',
    lead: 'DylanOS Explorer es el único gestor de archivos del sistema, construido sobre KIO: operaciones reales con progreso y deshacer.',
    points: [
      'Crea archivos y carpetas, renombra, copia y mueve con barra de progreso.',
      'Papelera con restauración y vaciado; Mayús+Supr borra de forma definitiva tras confirmar.',
      'Lugares del sistema, archivos ocultos con Ctrl+H y búsqueda con Ctrl+F.',
      'Las carpetas abiertas desde Spotlight o el escritorio siempre llegan a Explorer.',
    ],
    howTo: { label: 'Abrir Explorer', command: 'dylanos-explorer' },
  },
  {
    id: 'settings',
    title: 'Configuración del sistema',
    icon: 'settings',
    lead: 'DylanOS Configuration es el único centro de configuración: 20 secciones que ejecutan acciones reales del sistema.',
    points: [
      'Red, Bluetooth, Pantalla, Sonido, Energía, Cuentas, Fecha y hora, Privacidad y Accesibilidad.',
      'Personalización con Crimson Glass: vidrio translúcido con desenfoque del compositor.',
      'Gaming, IoT, Almacenamiento, Notificaciones, Actualizaciones y Pantalla de acceso.',
      'Abre una sección directamente con --page, por ejemplo network, sound o display.',
    ],
    howTo: { label: 'Abrir Configuration', command: 'dylanos-configuration' },
  },
  {
    id: 'windows',
    title: 'Ventanas y espacios',
    icon: 'layers',
    lead: 'Ventanas sin marco con controles integrados a la izquierda y dos escritorios virtuales listos para separar tareas.',
    points: [
      'Los semáforos de la izquierda cierran, minimizan y maximizan; arrastra desde la barra de título para mover.',
      'Las apps de terceros usan la decoración Aurorae Crimson Glass, coherente con las nativas.',
      'Dos escritorios virtuales por defecto para separar trabajo y ocio.',
      'Si una ventana no responde, abre DylanOS Process con Meta+Esc.',
    ],
    howTo: { label: 'Monitor de procesos', keys: ['Meta', 'Esc'] },
  },
]
