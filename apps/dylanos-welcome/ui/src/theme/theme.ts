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
