// Tokens del Centro de Control. El color de énfasis sale de
// `kdeglobals [General] AccentColor` (el mismo que elige DylanOS Configuration en
// Personalización → Color de énfasis); crimson (#DC143C) es el valor de fábrica
// cuando esa clave no existe. `applyAccent` recalcula los tonos derivados sobre
// el mismo objeto `c` que ya importa toda la interfaz, así que un cambio de
// acento no necesita tocar los componentes que lo consumen.
import { useState } from 'react'

const DEFAULT_ACCENT = '#dc143c'

function hexToRgb(hex: string): [number, number, number] | null {
  const m = /^#?([0-9a-fA-F]{6})$/.exec(hex.trim())
  if (!m) return null
  const n = parseInt(m[1], 16)
  return [(n >> 16) & 255, (n >> 8) & 255, n & 255]
}

function clamp(v: number, lo: number, hi: number) {
  return Math.max(lo, Math.min(hi, v))
}

function rgbToHsl(r: number, g: number, b: number): [number, number, number] {
  r /= 255; g /= 255; b /= 255
  const max = Math.max(r, g, b), min = Math.min(r, g, b)
  const l = (max + min) / 2
  let h = 0, s = 0
  const d = max - min
  if (d !== 0) {
    s = l > 0.5 ? d / (2 - max - min) : d / (max + min)
    switch (max) {
      case r: h = (g - b) / d + (g < b ? 6 : 0); break
      case g: h = (b - r) / d + 2; break
      default: h = (r - g) / d + 4
    }
    h *= 60
  }
  return [h, s * 100, l * 100]
}

function hslToRgb(h: number, s: number, l: number): [number, number, number] {
  s /= 100; l /= 100
  const k = (1 - Math.abs(2 * l - 1)) * s
  const x = k * (1 - Math.abs(((h / 60) % 2) - 1))
  const m = l - k / 2
  let rp = 0, gp = 0, bp = 0
  if (h < 60) { rp = k; gp = x }
  else if (h < 120) { rp = x; gp = k }
  else if (h < 180) { gp = k; bp = x }
  else if (h < 240) { gp = x; bp = k }
  else if (h < 300) { rp = x; bp = k }
  else { rp = k; bp = x }
  return [Math.round((rp + m) * 255), Math.round((gp + m) * 255), Math.round((bp + m) * 255)]
}

function hex2(v: number) {
  const s = clamp(v, 0, 255).toString(16)
  return s.length < 2 ? '0' + s : s
}

function toHex([r, g, b]: [number, number, number]) {
  return '#' + hex2(r) + hex2(g) + hex2(b)
}

function toRgba([r, g, b]: [number, number, number], a: number) {
  return `rgba(${r},${g},${b},${a})`
}

function mix(base: [number, number, number], target: [number, number, number], t: number): [number, number, number] {
  return [0, 1, 2].map((i) => Math.round(base[i] + (target[i] - base[i]) * t)) as [number, number, number]
}

export const c = {
  accent: DEFAULT_ACCENT,
  crimson: DEFAULT_ACCENT,
  gradTop: '#ff2a54',
  gradBottom: '#ad0a2a',
  gradHoverTop: '#ff4467',
  gradHoverBottom: '#c90e33',
  gradDownTop: '#9c0b28',
  gradDownBottom: '#7a051d',
  edge: 'rgba(233,109,134,0.55)',
  edgeSoft: 'rgba(241,142,162,0.6)',
  panelTop: 'rgba(48,12,19,0.86)',
  panelBottom: 'rgba(27,7,11,0.92)',
  sheetTop: 'rgba(39,11,17,0.98)',
  sheetBottom: 'rgba(16,6,8,0.99)',
  // Capa bajo los botones circulares: casi del todo transparente, para que el
  // blur del compositor (Crimson Glass) se note detrás en vez de leerse como
  // un disco sólido. `card`/`cardHover` (pastillas y tarjetas grandes) se
  // quedan algo más marcados, por legibilidad de texto.
  buttonFill: 'rgba(255,255,255,0.028)',
  buttonFillBottom: 'rgba(255,255,255,0.008)',
  buttonHover: 'rgba(255,255,255,0.065)',
  buttonHoverBottom: 'rgba(255,255,255,0.02)',
  buttonShadow: 'rgba(0,0,0,0.16)',
  card: 'rgba(255,255,255,0.075)',
  cardBottom: 'rgba(255,255,255,0.03)',
  cardHover: 'rgba(255,255,255,0.12)',
  cardHoverBottom: 'rgba(255,255,255,0.05)',
  cardBorder: 'rgba(255,255,255,0.11)',
  track: 'rgba(0,0,0,0.45)',
  fill: '#ff1f48',
  fillStart: '#c90e33',
  text: '#ffffff',
  dim: '#b3b3b3',
  muted: '#8a8384',
  selected: 'rgba(220,20,60,0.24)',
  selectedBorder: 'rgba(255,82,116,0.55)',
  row: 'rgba(255,255,255,0.05)',
  rowHover: 'rgba(255,255,255,0.1)',
  shadowRed: 'rgba(220,20,60,0.5)',
  glow: 'rgba(220,20,60,0.34)',
  glowFade: 'rgba(220,20,60,0)',
}

/** Recalcula los tonos que dependen del acento, mutando `c` in situ. */
export function applyAccent(hex: string | null | undefined) {
  const rgb = hexToRgb(hex || DEFAULT_ACCENT) ?? hexToRgb(DEFAULT_ACCENT)!
  const [h, s, l] = rgbToHsl(...rgb)
  const tone = (dl: number, ds: number) => toHex(hslToRgb(h, clamp(s + ds, 0, 100), clamp(l + dl, 0, 100)))
  const toneRgb = (dl: number, ds: number) => hslToRgb(h, clamp(s + ds, 0, 100), clamp(l + dl, 0, 100))

  Object.assign(c, {
    accent: toHex(rgb),
    crimson: toHex(rgb),
    gradTop: tone(10, 15),
    gradBottom: tone(-11, 6),
    gradHoverTop: tone(16, 17),
    gradHoverBottom: tone(-5, 4),
    gradDownTop: tone(-14, 5),
    gradDownBottom: tone(-22, 9),
    edge: toRgba(toneRgb(20, -10), 0.55),
    edgeSoft: toRgba(toneRgb(28, -5), 0.6),
    panelTop: toRgba(mix([10, 10, 10], rgb, 0.18), 0.86),
    panelBottom: toRgba(mix([5, 5, 5], rgb, 0.1), 0.92),
    sheetTop: toRgba(mix([10, 10, 10], rgb, 0.14), 0.98),
    sheetBottom: toRgba(mix([5, 5, 5], rgb, 0.05), 0.99),
    fill: tone(16, 17),
    fillStart: tone(-5, 4),
    selected: toRgba(rgb, 0.24),
    selectedBorder: toRgba(toneRgb(20, -10), 0.55),
    shadowRed: toRgba(rgb, 0.5),
    glow: toRgba(rgb, 0.34),
    glowFade: toRgba(rgb, 0),
  })
}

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
