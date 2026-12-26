import type { Step } from './types'

export const steps: Step[] = [
  { id: 'welcome', title: 'Bienvenida', subtitle: 'Empieza aquí', icon: 'sparkles' },
  { id: 'tour', title: 'Conoce DylanOS', subtitle: 'Escritorio, menú y ventanas', icon: 'compass' },
  { id: 'apps', title: 'Aplicaciones', subtitle: 'Lo que tienes instalado', icon: 'grid' },
  { id: 'shortcuts', title: 'Atajos de teclado', subtitle: 'Trabaja más rápido', icon: 'keyboard' },
  { id: 'packages', title: 'Paquetes', subtitle: 'Personaliza tu sistema', icon: 'package' },
  { id: 'finish', title: 'Listo', subtitle: 'Resumen y primeros pasos', icon: 'check' },
]
