import { createContext, useCallback, useContext, useEffect, useMemo, useReducer, useState, type ReactNode } from 'react'
import { appNotes } from '../data/apps'
import { packageDefs } from '../data/packages'
import { shortcutCategories } from '../data/shortcuts'
import { steps } from '../data/steps'
import type { LookupResult, PackageChoice, PackageReal, RealApp, StepId, SystemReal } from '../data/types'
import { core, windowCommand } from '../host/native'
import { ThemeProvider, applyAccent, type Appearance } from '../theme/theme'

interface State {
  index: number
  direction: 1 | -1
  visited: number
  packageChoice: PackageChoice
  appearance: Appearance
  appearanceTouched: boolean
  showAtLogin: boolean
  closed: boolean
}

type Action =
  | { type: 'go'; index: number; force?: boolean }
  | { type: 'package'; choice: PackageChoice }
  | { type: 'appearance'; value: Appearance; touched: boolean }
  | { type: 'showAtLogin'; value: boolean }
  | { type: 'close' }
  | { type: 'reopen' }

function reducer(s: State, a: Action): State {
  switch (a.type) {
    case 'go': {
      const index = Math.max(0, Math.min(steps.length - 1, a.index))
      if (index === s.index) return s
      return { ...s, index, direction: index > s.index ? 1 : -1, visited: Math.max(s.visited, index) }
    }
    case 'package': return { ...s, packageChoice: a.choice }
    case 'appearance': return { ...s, appearance: a.value, appearanceTouched: s.appearanceTouched || a.touched }
    case 'showAtLogin': return { ...s, showAtLogin: a.value }
    case 'close': return { ...s, closed: true }
    case 'reopen': return { ...s, closed: false, index: 0, direction: -1 }
  }
}

export interface RealData {
  system: SystemReal | null
  apps: RealApp[] | null
  shortcuts: LookupResult[] | null
  packages: Record<string, PackageReal | undefined>
  errors: string[]
}

interface Api extends State {
  stepId: StepId
  data: RealData
  next(): void
  back(): void
  goTo(id: StepId): void
  choosePackage(c: PackageChoice): void
  setAppearance(a: Appearance): void
  setShowAtLogin(v: boolean): void
  finish(): void
  reopen(): void
  launch(id: string): Promise<void>
}

const Ctx = createContext<Api | null>(null)

const shortcutQueries = shortcutCategories
  .reduce<string[]>((acc, c) => acc.concat(c.items.map((i) => i.query || '')), [])
  .filter((q) => q !== '')
  .join(';')

export function WelcomeProvider({ children }: { children: ReactNode }) {
  const [state, dispatch] = useReducer(reducer, {
    index: 0, direction: 1, visited: 0, packageChoice: null,
    appearance: 'dark', appearanceTouched: false, showAtLogin: false, closed: false,
  })
  const [data, setData] = useState<RealData>({ system: null, apps: null, shortcuts: null, packages: {}, errors: [] })

  useEffect(() => {
    const fail = (what: string) => (e: Error) =>
      setData((d) => ({ ...d, errors: [...d.errors, `${what}: ${e.message}`] }))
    core<SystemReal>('system')
      .then((system) => {
        // El color de énfasis del sistema tiñe la paleta antes del siguiente render.
        applyAccent(system.accent)
        setData((d) => ({ ...d, system }))
      })
      .catch(fail('sistema'))
    core<RealApp[]>('apps', appNotes.map((n) => n.id).join(',')).then((apps) => setData((d) => ({ ...d, apps }))).catch(fail('apps'))
    core<LookupResult[]>('shortcuts', shortcutQueries).then((shortcuts) => setData((d) => ({ ...d, shortcuts }))).catch(fail('atajos'))
    core<{ show_at_login?: string }>('state').then((s) => {
      if (s.show_at_login === '1') dispatch({ type: 'showAtLogin', value: true })
    }).catch(fail('estado'))
    // apt-get -s tarda; cada paquete llega cuando está listo.
    packageDefs.forEach((p) =>
      core<PackageReal>('package', p.id)
        .then((r) => setData((d) => ({ ...d, packages: { ...d.packages, [p.id]: r } })))
        .catch(fail(`paquete ${p.id}`)),
    )
  }, [])

  // Gancho de QA: `--eval "__goto(2)"` salta a un paso (offscreen).
  useEffect(() => {
    ;(globalThis as any).__goto = (i: number) => dispatch({ type: 'go', index: i, force: true })
  }, [])

  // La apariencia inicial es la real del sistema, salvo que el usuario ya haya elegido.
  useEffect(() => {
    const real = data.system?.appearance
    if (real && !state.appearanceTouched) dispatch({ type: 'appearance', value: real, touched: false })
  }, [data.system, state.appearanceTouched])

  const api = useMemo<Api>(() => ({
    ...state,
    stepId: steps[state.index].id,
    data,
    next: () => dispatch({ type: 'go', index: state.index + 1 }),
    back: () => dispatch({ type: 'go', index: state.index - 1 }),
    goTo: (id) => dispatch({ type: 'go', index: steps.findIndex((s) => s.id === id) }),
    choosePackage: (choice) => dispatch({ type: 'package', choice }),
    setAppearance: (value) => {
      dispatch({ type: 'appearance', value, touched: true })
      core('appearance', value).catch((e: Error) => setData((d) => ({ ...d, errors: [...d.errors, `apariencia: ${e.message}`] })))
    },
    setShowAtLogin: (value) => dispatch({ type: 'showAtLogin', value }),
    finish: () => {
      core('state_set', `show_at_login=${state.showAtLogin ? '1' : '0'}`).catch(() => {})
      if (state.packageChoice) core('state_set', `package=${state.packageChoice}`).catch(() => {})
      core('seen').catch(() => {})
      dispatch({ type: 'close' })
    },
    reopen: () => dispatch({ type: 'reopen' }),
    launch: (id) => core('launch', id).then(() => undefined),
  }), [state, data])

  return (
    <Ctx.Provider value={api}>
      <ThemeProvider appearance={state.appearance}>{children}</ThemeProvider>
    </Ctx.Provider>
  )
}

export function useWelcome() {
  const v = useContext(Ctx)
  if (!v) throw new Error('useWelcome fuera de WelcomeProvider')
  return v
}

export const useClose = () => useCallback(() => windowCommand('close'), [])
