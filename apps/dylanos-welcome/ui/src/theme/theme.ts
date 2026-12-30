// Tokens de DylanOS Welcome. Fuente: scripts/theme-tokens/ThemeTokens/ThemeTokens.qml
// y la paleta de ventana de apps/dylanos-configuration/qml/theme/Theme.qml.
import { createContext, createElement, useContext, useState, type ReactNode } from 'react'

export type Palette = {
  mode: 'dark' | 'light'
  winTop: string; winMid: string; winBottom: string; sidebar: string
  surface: string; surfaceHover: string; surfaceStrong: string
  border: string; borderStrong: string
  text: string; dim: string; muted: string; track: string; field: string
  specular: string; accentText: string; accentSoft: string; accentLine: string; tile: string
}

export const brand = {
  crimson: '#dc143c',
  crimsonHover: '#ff4565',
  gradTop: '#e81740',
  gradBottom: '#ad0a2a',
  gradHoverTop: '#ff2a54',
  gradHoverBottom: '#c90e33',
  gradPressedTop: '#9c0b28',
  gradPressedBottom: '#7a051d',
  focus: '#ff5274',
  // Texto sobre el acento: oscuro con acentos claros (ámbar, verde).
  onAccent: '#ffffff',
}

export const radius = { window: 26, card: 14, tile: 11, control: 10 }

const dark: Palette = {
  mode: 'dark',
  winTop: 'rgba(34,22,24,0.95)',
  winMid: 'rgba(16,12,13,0.97)',
  winBottom: 'rgba(40,10,14,0.95)',
  sidebar: 'rgba(0,0,0,0.22)',
  surface: 'rgba(255,255,255,0.035)',
  surfaceHover: 'rgba(255,255,255,0.07)',
  surfaceStrong: 'rgba(255,255,255,0.09)',
  border: 'rgba(255,255,255,0.075)',
  borderStrong: 'rgba(255,255,255,0.14)',
  text: '#f4f1f1',
  dim: '#a9a3a4',
  muted: '#7d7677',
  track: 'rgba(255,255,255,0.14)',
  field: 'rgba(255,255,255,0.05)',
  specular: 'rgba(255,255,255,0.16)',
  accentText: '#ff6b86',
  accentSoft: 'rgba(220,20,60,0.16)',
  accentLine: 'rgba(220,20,60,0.5)',
  tile: '#101010',
}


const light: Palette = {
  mode: 'light',
  winTop: 'rgba(250,246,246,0.96)',
  winMid: 'rgba(240,232,233,0.97)',
  winBottom: 'rgba(232,224,225,0.96)',
  sidebar: 'rgba(255,255,255,0.55)',
  surface: 'rgba(0,0,0,0.035)',
  surfaceHover: 'rgba(0,0,0,0.07)',
  surfaceStrong: 'rgba(0,0,0,0.1)',
  border: 'rgba(0,0,0,0.09)',
  borderStrong: 'rgba(0,0,0,0.16)',
  text: '#1c1516',
  dim: '#6b6264',
  muted: '#8b8284',
  track: 'rgba(0,0,0,0.18)',
  field: 'rgba(0,0,0,0.045)',
  specular: 'rgba(255,255,255,0.8)',
  accentText: '#b80f33',
  accentSoft: 'rgba(220,20,60,0.12)',
  accentLine: 'rgba(220,20,60,0.5)',
  tile: '#f4eeee',
}

export type Appearance = 'dark' | 'light'
export const palettes: Record<Appearance, Palette> = { dark, light }

// ── Color de énfasis del sistema ───────────────────────────────────────
// El núcleo lee `kdeglobals [General] AccentColor` (Configuration →
// Personalización). `tint` es el mismo algoritmo que ThemeTokens.tint() de
// las apps QML: traslada un color diseñado sobre crimson a la familia del
// acento (giro de tono, saturación proporcional y brillo según saturación);
// con el acento de fábrica todo queda idéntico. `applyAccent` muta `brand`
// y las paletas in situ, así que los componentes no cambian.
const BRAND = '#dc143c'
type Rgba = { r: number; g: number; b: number; a: number }
type Hsl = { h: number; s: number; l: number }
let accentRgb: Rgba = parseColor(BRAND)!

function parseColor(spec: string): Rgba | null {
  const hex = /^#?([0-9a-fA-F]{6})$/.exec(spec.trim())
  if (hex) {
    const n = parseInt(hex[1], 16)
    return { r: ((n >> 16) & 255) / 255, g: ((n >> 8) & 255) / 255, b: (n & 255) / 255, a: 1 }
  }
  const rgba = /^rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*(?:,\s*([\d.]+)\s*)?\)$/.exec(spec.trim())
  if (rgba) return { r: +rgba[1] / 255, g: +rgba[2] / 255, b: +rgba[3] / 255, a: rgba[4] === undefined ? 1 : +rgba[4] }
  return null
}

function toHsl(c: Rgba): Hsl {
  const max = Math.max(c.r, c.g, c.b), min = Math.min(c.r, c.g, c.b)
  const l = (max + min) / 2, d = max - min
  if (d === 0) return { h: -1, s: 0, l }
  const s = l > 0.5 ? d / (2 - max - min) : d / (max + min)
  const h = max === c.r ? (c.g - c.b) / d + (c.g < c.b ? 6 : 0) : max === c.g ? (c.b - c.r) / d + 2 : (c.r - c.g) / d + 4
  return { h: h / 6, s, l }
}

function fromHsl(h: number, s: number, l: number): [number, number, number] {
  const f = (n: number) => {
    const k = (n + h * 12) % 12
    const a = s * Math.min(l, 1 - l)
    return Math.round((l - a * Math.max(-1, Math.min(k - 3, 9 - k, 1))) * 255)
  }
  return [f(0), f(8), f(4)]
}

function format([r, g, b]: [number, number, number], a: number) {
  const hex2 = (v: number) => (v < 16 ? '0' : '') + v.toString(16)
  if (a >= 1) return '#' + hex2(r) + hex2(g) + hex2(b)
  return `rgba(${r},${g},${b},${+a.toFixed(3)})`
}

/** Traslada un color diseñado sobre crimson (`#rrggbb` o `rgba()`) al acento. */
export function tint(designed: string): string {
  const c = parseColor(designed)
  if (!c) return designed
  const d = toHsl(c), a = toHsl(accentRgb), b = toHsl(parseColor(BRAND)!)
  if (d.h < 0 || (accentRgb.r === parseColor(BRAND)!.r && accentRgb.g === parseColor(BRAND)!.g && accentRgb.b === parseColor(BRAND)!.b))
    return designed
  const weight = Math.min(1, d.s / b.s)
  const sat = a.h < 0 ? 0 : Math.min(1, (d.s * a.s) / b.s)
  let hue = a.h < 0 ? 0 : d.h + a.h - b.h
  hue -= Math.floor(hue)
  const light = Math.max(0, Math.min(1, d.l + (a.l - b.l) * weight))
  return format(fromHsl(hue, sat, light), c.a)
}

/** El acento con transparencia: sustituye a los `rgba(220,20,60,α)` del diseño. */
export function accentA(alpha: number): string {
  return tint(`rgba(220,20,60,${alpha})`)
}

function luminance(c: Rgba) {
  const lin = (v: number) => (v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4))
  return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
}

const designed = {
  brand: { ...brand },
  dark: { accentText: dark.accentText, accentSoft: dark.accentSoft, accentLine: dark.accentLine, winTop: dark.winTop, winBottom: dark.winBottom },
  light: { accentText: light.accentText, accentSoft: light.accentSoft, accentLine: light.accentLine },
}

/** Recalcula los tonos que dependen del acento, mutando `brand` y las paletas. */
export function applyAccent(hex: string | null | undefined) {
  accentRgb = parseColor(hex || BRAND) ?? parseColor(BRAND)!
  for (const key of Object.keys(designed.brand) as (keyof typeof brand)[]) {
    if (key !== 'onAccent') brand[key] = tint(designed.brand[key])
  }
  brand.onAccent = luminance(accentRgb) > 0.4 ? '#0a0a0a' : '#ffffff'
  for (const mode of ['dark', 'light'] as const) {
    const base = designed[mode] as Record<string, string>
    const target = palettes[mode] as unknown as Record<string, string>
    for (const key of Object.keys(base)) target[key] = tint(base[key])
  }
}

interface ThemeCtx {
  appearance: Appearance
  t: Palette
}
const Ctx = createContext<ThemeCtx>({ appearance: 'dark', t: dark })

export function ThemeProvider({ appearance, children }: { appearance: Appearance; children: ReactNode }) {
  return createElement(Ctx.Provider, { value: { appearance, t: palettes[appearance] } }, children)
}
export const useTheme = () => useContext(Ctx).t
export const useAppearance = () => useContext(Ctx).appearance

/** Estado de interacción común a todos los controles. */
export function usePress(disabled = false) {
  const [hover, setHover] = useState(false)
  const [down, setDown] = useState(false)
  return {
    hover: hover && !disabled,
    down: down && !disabled,
    bind: {
      onEnter: () => setHover(true),
      onLeave: () => {
        setHover(false)
        setDown(false)
      },
      onDown: () => setDown(true),
      onUp: () => setDown(false),
    },
  }
}
