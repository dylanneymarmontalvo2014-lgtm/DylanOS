// Estado real del sistema (núcleo Rust) y acciones del Centro de Control.
import { createContext, createElement, useCallback, useContext, useEffect, useRef, useState, type ReactNode } from 'react'
import { core, windowCommand } from '../host/native'
import { applyAccent } from '../theme'
import { emptyState, type LauncherId, type State } from './types'

export type Sheet = null | 'wifi' | 'bluetooth' | 'focus' | 'audio'
type Module = Exclude<keyof State, 'launchers' | 'kdeconnect'>
const ALL: (keyof State)[] = ['audio', 'focus', 'appearance', 'brightness', 'media', 'launchers', 'kdeconnect', 'wifi', 'bluetooth']

interface Store {
  s: State
  loaded: boolean
  /** Módulos que ya respondieron al menos una vez (antes no se muestra «No detectado»). */
  ready(key: keyof State): boolean
  sheet: Sheet
  notice: string | null
  openSheet(sheet: Sheet): void
  patch<K extends keyof State>(key: K, value: Partial<State[K]>): void
  act(name: string, arg: string, refresh?: Module, delay?: number): void
  refresh(module: Module): void
  launch(id: LauncherId): void
  hold(on: boolean): void
}

const Ctx = createContext<Store | null>(null)
const POLL_MS = 4000

export function StoreProvider({ children }: { children: ReactNode }) {
  const [s, setS] = useState<State>(emptyState)
  const [loaded, setLoaded] = useState(false)
  const [sheet, setSheet] = useState<Sheet>(null)
  const [notice, setNotice] = useState<string | null>(null)
  const held = useRef(0)
  const noticeTimer = useRef(0)

  const say = useCallback((msg: string) => {
    setNotice(msg)
    clearTimeout(noticeTimer.current)
    noticeTimer.current = setTimeout(() => setNotice(null), 3500)
  }, [])

  // Cada módulo se consulta por separado: los rápidos (audio, No molestar)
  // aparecen al instante aunque otro (p. ej. bluetoothctl sin adaptador) tarde.
  const [seen, setSeen] = useState<Record<string, boolean>>({})
  const inFlight = useRef<Record<string, boolean>>({})
  const loadAll = useCallback(() => {
    if (held.current > 0) return
    for (const key of ALL) {
      if (inFlight.current[key]) continue
      inFlight.current[key] = true
      core<State[typeof key]>(key)
        .then((v) => {
          // El color de énfasis (kdeglobals, el que elige DylanOS Configuration en
          // Personalización) recoloreta la interfaz antes de pintar el nuevo estado.
          if (key === 'appearance') applyAccent((v as State['appearance']).accent)
          if (held.current === 0) setS((prev) => ({ ...prev, [key]: v }))
          setSeen((prev) => (prev[key] ? prev : { ...prev, [key]: true }))
          setLoaded(true)
        })
        .catch((e) => say(String(e.message || e)))
        .then(() => { inFlight.current[key] = false })
    }
  }, [say])

  const refresh = useCallback((module: Module) => {
    core<State[Module]>(module)
      .then((v) => {
        if (module === 'appearance') applyAccent((v as State['appearance']).accent)
        setS((prev) => ({ ...prev, [module]: v }))
      })
      .catch(() => {})
  }, [])

  useEffect(() => {
    loadAll()
    const id = setInterval(loadAll, POLL_MS)
    return () => clearInterval(id)
  }, [loadAll])

  const store: Store = {
    s,
    loaded,
    ready: (key) => !!seen[key],
    sheet,
    notice,
    openSheet: setSheet,
    patch(key, value) {
      setS((prev) => ({ ...prev, [key]: { ...(prev[key] as object), ...value } }))
    },
    act(name, arg, module, delay = 250) {
      core(name, arg)
        .then(() => {
          if (module) setTimeout(() => refresh(module), delay)
        })
        .catch((e) => {
          say(String(e.message || e))
          if (module) refresh(module)
        })
    },
    refresh,
    launch(id) {
      core('launch', id)
        .then(() => windowCommand('close'))
        .catch((e) => say(String(e.message || e)))
    },
    hold(on) {
      held.current = Math.max(0, held.current + (on ? 1 : -1))
    },
  }
  return createElement(Ctx.Provider, { value: store }, children)
}

export function useStore(): Store {
  const v = useContext(Ctx)
  if (!v) throw new Error('StoreProvider ausente')
  return v
}
