import { Img } from '../host/primitives'
import { assetPath } from '../host/native'
import type { AppNotes, RealApp } from '../data/types'
import { iconPaths } from './icons'

// Icono real del tema cuando está instalado; si no, el SVG oficial incluido en
// assets/icons; y para apps sin icono propio, un glifo sobre la baldosa oscura.
export default function AppIcon({ app, notes, size = 44 }: { app?: RealApp; notes: AppNotes; size?: number }) {
  return (
    <Img
      icon={app?.icon ?? undefined} src={notes.bundledIcon ? assetPath(notes.bundledIcon) : undefined}
      fallbackD={iconPaths[notes.glyph ?? 'grid']} w={size} h={size} fit="contain"
    />
  )
}
