export type StepId = 'welcome' | 'tour' | 'apps' | 'shortcuts' | 'packages' | 'finish'

export type IconName =
  | 'sparkles' | 'compass' | 'grid' | 'keyboard' | 'package' | 'check' | 'arrowRight'
  | 'arrowLeft' | 'chevronRight' | 'monitor' | 'menu' | 'sliders' | 'folder' | 'settings'
  | 'layers' | 'search' | 'terminal' | 'gamepad' | 'code' | 'chip' | 'sun' | 'moon'
  | 'info' | 'globe' | 'home' | 'command' | 'download' | 'bell' | 'wifi' | 'bluetooth'
  | 'play' | 'trash' | 'ban' | 'refresh'

export interface Step {
  id: StepId
  title: string
  subtitle: string
  icon: IconName
}

export type TourId = 'desktop' | 'menu' | 'control' | 'files' | 'settings' | 'windows'

export interface TourTopic {
  id: TourId
  title: string
  icon: IconName
  lead: string
  points: string[]
  howTo: { label: string; keys?: string[]; command?: string }
}

/** Datos editoriales de una app; el resto (nombre, icono, comando) sale del .desktop real. */
export interface AppNotes {
  id: string
  category: string
  mainFunction: string
  tip: string
  bundledIcon?: string
  glyph?: IconName
  thirdParty?: boolean
  inDock?: boolean
}

export interface RealApp {
  id: string
  name: string | null
  genericName: string | null
  comment: string | null
  icon: string | null
  exec: string | null
}

export type ShortcutSource = 'leido' | 'predeterminado' | 'codigo'

export interface ShortcutDef {
  action: string
  /** componente|acción en kglobalshortcutsrc (atajos globales). */
  query?: string
  /** Valor documentado cuando el archivo no lo trae. */
  fallback: string[]
  /** Atajo interno de una app (leído del código fuente), no global. */
  context?: string
  reference?: string
}

export type ShortcutCategoryId = 'system' | 'windows' | 'navigation' | 'desktop' | 'apps'

export interface ShortcutCategory {
  id: ShortcutCategoryId
  title: string
  icon: IconName
  description: string
  items: ShortcutDef[]
}

export interface LookupResult {
  query: string
  found: boolean
  current?: string[]
  default?: string[]
}

export type PackageId = 'iot' | 'gaming' | 'development'
export type PackageChoice = PackageId | 'none' | null

export interface PackageDef {
  id: PackageId
  name: string
  tagline: string
  icon: IconName
  description: string
  highlights: string[]
  components: { name: string; detail: string }[]
  profiles?: string[]
}

export interface PackageReal {
  id: string
  available: boolean
  total?: number
  installed?: number
  missing?: number
  apt?: 'ok' | 'sin-catalogo' | 'error'
  downloadBytes?: number | null
  diskBytes?: number | null
  toInstall?: number
  unavailable?: string[]
  message?: string
}

export interface SystemReal {
  osName: string | null
  osVersion: string | null
  user: string | null
  hostname: string | null
  session: string | null
  live: boolean
  colorScheme: string | null
  accent: string | null
  appearance: 'dark' | 'light' | null
  crimsonGlass: boolean
}
