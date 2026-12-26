import { useEffect, useMemo, useState } from 'react'
import { Text, View } from '../host/primitives'
import type { KeyEvent } from '../host/primitives'
import { Badge, Icon, Kbd, PageHeader, Switch } from '../components/controls'
import { Page, StepFooter } from '../components/Page'
import { keyLabel, shortcutCategories } from '../data/shortcuts'
import type { LookupResult, ShortcutCategoryId, ShortcutDef, ShortcutSource } from '../data/types'
import { useWelcome } from '../state/WelcomeContext'
import { brand, usePress, useTheme } from '../theme/theme'

interface Resolved {
  def: ShortcutDef
  keys: string[]
  source: ShortcutSource
  unassigned: boolean
}

function resolve(def: ShortcutDef, lookups: LookupResult[] | null): Resolved {
  if (!def.query) return { def, keys: def.fallback, source: 'codigo', unassigned: false }
  const hit = lookups?.find((l) => l.query === def.query)
  if (hit?.found) {
    const first = hit.current?.[0]
    return first
      ? { def, keys: first.split('+'), source: 'leido', unassigned: false }
      : { def, keys: [], source: 'leido', unassigned: true }
  }
  return { def, keys: def.fallback, source: 'predeterminado', unassigned: false }
}

const normalized: Record<string, string> = {
  ArrowLeft: 'Left', ArrowRight: 'Right', ArrowUp: 'Up', ArrowDown: 'Down', Escape: 'Esc', Delete: 'Del', Enter: 'Return',
  ' ': 'Space', PageUp: 'PgUp', PageDown: 'PgDown', Backspace: 'Backspace',
}

function signature(keys: string[]) {
  return keys.map((k) => (k.length === 1 ? k.toUpperCase() : k).toLowerCase()).sort().join('+')
}

function comboOf(ev: KeyEvent): string[] | null {
  if (!ev.key) return null
  const main = normalized[ev.key] ?? (ev.key.length === 1 ? ev.key.toUpperCase() : ev.key)
  const mods: string[] = []
  if (ev.ctrl) mods.push('Ctrl')
  if (ev.alt) mods.push('Alt')
  if (ev.shift) mods.push('Shift')
  if (ev.meta) mods.push('Meta')
  return [...mods, main]
}

function CatTab({ label, icon, active, onClick }: { label: string; icon: (typeof shortcutCategories)[number]['icon']; active: boolean; onClick: () => void }) {
  const t = useTheme()
  const p = usePress()
  return (
    <View
      dir="row" align="center" gap={6} h={32} pad={[0, 11]} radius={9} bg={active ? t.surfaceStrong : p.hover ? t.surface : 'rgba(0,0,0,0)'}
      borderW={active ? 1 : 0} borderColor={brand.crimson} transition={140} focusable onClick={onClick} {...p.bind}
    >
      <Icon name={icon} size={16} color={active ? t.text : t.dim} />
      <Text size={13} weight={550} color={active ? t.text : t.dim}>{label}</Text>
    </View>
  )
}

export default function ShortcutsPage() {
  const t = useTheme()
  const { data } = useWelcome()
  const [category, setCategory] = useState<ShortcutCategoryId>('system')
  const [practice, setPractice] = useState(false)
  const [pressed, setPressed] = useState<string[] | null>(null)

  const all = useMemo(
    () => shortcutCategories.map((c) => ({ c, items: c.items.map((d) => resolve(d, data.shortcuts)) })),
    [data.shortcuts],
  )
  const current = all.find((x) => x.c.id === category)!
  const match = useMemo(() => {
    if (!pressed) return null
    const sig = signature(pressed)
    for (const x of all) {
      const item = x.items.find((r) => r.keys.length > 0 && signature(r.keys) === sig)
      if (item) return { category: x.c.id, item }
    }
    return null
  }, [pressed, all])

  useEffect(() => {
    if (match) setCategory(match.category)
  }, [match])

  // El modo práctica captura el teclado de toda la ventana.
  useEffect(() => {
    if (!practice) { setPressed(null); return }
    ;(globalThis as any).__practiceKey = (ev: KeyEvent) => {
      if (ev.key === 'Escape' && !ev.ctrl && !ev.alt && !ev.shift && !ev.meta) { setPractice(false); return true }
      const combo = comboOf(ev)
      if (combo) setPressed(combo)
      return true
    }
    return () => { (globalThis as any).__practiceKey = undefined }
  }, [practice])

  return (
    <Page footer={<StepFooter />}>
      <PageHeader
        eyebrow="Paso 4 · Atajos de teclado" title="Menos clics, más fluidez"
        lead="Los atajos más útiles, por categoría. Los globales se leen de tu configuración real (kglobalshortcutsrc); cada uno indica de dónde sale."
      />
      <View dir="row" wrap align="center" gap={16} justify="between" m={[0, 0, 16, 0]}>
        <View dir="row" wrap gap={4} pad={3} radius={12} bg={t.field} borderW={1} borderColor={t.border}>
          {shortcutCategories.map((c) => (
            <CatTab key={c.id} label={c.title} icon={c.icon} active={c.id === category} onClick={() => setCategory(c.id)} />
          ))}
        </View>
        <View w={232}>
          <Switch label="Modo práctica" description="Pulsa una combinación · Esc sale" checked={practice} onChange={setPractice} />
        </View>
      </View>

      {practice && (
        <View dir="row" align="center" gap={16} minH={56} pad={[12, 16]} radius={14} m={[0, 0, 16, 0]}
              borderW={1} borderColor={match ? 'rgba(220,20,60,0.6)' : t.borderStrong} bg={match ? 'rgba(220,20,60,0.1)' : 'rgba(0,0,0,0)'}>
          {pressed ? <Kbd keys={pressed.map(keyLabel)} /> : <Text size={13} italic color={t.dim}>Esperando una combinación…</Text>}
          <Text size={13} color={match ? t.text : t.dim} flex={1}>
            {match ? match.item.def.action : pressed ? 'Esa combinación no está en la guía.' : 'Las teclas que reserva el sistema (Meta, Alt+Tab) pueden no llegar a la ventana.'}
          </Text>
        </View>
      )}

      <View key={category} anim={{ opacity: [0, 1], ty: [6, 0], dur: 180 }}>
        <View m={[0, 0, 8, 0]}><Text size={13} color={t.dim}>{current.c.description}</Text></View>
        <View>
          <View h={1} bg={t.border} />
          {current.items.map((r) => {
            const hit = match?.item === r
            return (
              <View key={r.def.action} dir="row" align="center" gap={16} minH={52} pad={[8, 12]} bg={hit ? 'rgba(220,20,60,0.14)' : 'rgba(0,0,0,0)'} transition={180}>
                {hit && <View abs left={0} top={0} bottom={0} w={3} bg={brand.crimson} />}
                <View abs left={0} right={0} bottom={0} h={1} bg={t.border} />
                <View flex={1} dir="row" wrap align="center" gap={8}>
                  <Text size={13.5} weight={520} color={t.text}>{r.def.action}</Text>
                  {r.def.context && <Badge label={r.def.context} tone="dashed" />}
                </View>
                <SourceBadge source={r.source} />
                {r.unassigned ? <Text size={12} italic color={t.muted}>Sin asignar</Text> : <Kbd keys={r.keys.map(keyLabel)} />}
              </View>
            )
          })}
        </View>
      </View>

      <View dir="row" wrap rowGap={8} colGap={22} m={[18, 0, 0, 0]}>
        <Legend source="leido" text="leído de tu configuración" />
        <Legend source="predeterminado" text="el archivo aún no trae esa acción" />
        <Legend source="codigo" text="atajo interno de la app" />
      </View>
    </Page>
  )
}

function Legend({ source, text }: { source: ShortcutSource; text: string }) {
  const t = useTheme()
  return (
    <View dir="row" align="center" gap={8}>
      <SourceBadge source={source} />
      <Text size={12} color={t.muted}>{text}</Text>
    </View>
  )
}

function SourceBadge({ source }: { source: ShortcutSource }) {
  return <Badge label={source === 'leido' ? 'Leído' : source === 'predeterminado' ? 'Predeterminado' : 'Código'} tone={source === 'leido' ? 'accent' : source === 'codigo' ? 'neutral' : 'dashed'} />
}
