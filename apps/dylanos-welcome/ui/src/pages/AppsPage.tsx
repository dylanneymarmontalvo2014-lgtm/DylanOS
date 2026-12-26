import { useMemo, useState } from 'react'
import { Input, Text, View } from '../host/primitives'
import AppIcon from '../components/AppIcon'
import { Badge, Button, Icon, PageHeader } from '../components/controls'
import { Page, StepFooter } from '../components/Page'
import { appNotes } from '../data/apps'
import type { AppNotes, RealApp } from '../data/types'
import { useWelcome } from '../state/WelcomeContext'
import { brand, usePress, useTheme } from '../theme/theme'

interface Entry {
  notes: AppNotes
  app: RealApp
}

const cleanExec = (exec: string | null) => (exec ?? '').replace(/\s%[a-zA-Z%]/g, '').trim()

function Row({ e, selected, onClick }: { e: Entry; selected: boolean; onClick: () => void }) {
  const t = useTheme()
  const p = usePress()
  return (
    <View
      dir="row" align="center" gap={12} pad={[7, 10]} radius={10} borderW={selected ? 1 : 0} borderColor="rgba(220,20,60,0.5)"
      bg={selected ? 'rgba(220,20,60,0.18)' : p.hover ? t.surfaceHover : 'rgba(0,0,0,0)'} transition={140} focusable onClick={onClick} {...p.bind}
    >
      <AppIcon app={e.app} notes={e.notes} size={34} />
      <View flex={1} minW={0}>
        <Text size={13.5} weight={560} color={t.text} lines={1} ellipsis>{e.app.name ?? e.notes.id}</Text>
        <Text size={11} color={t.dim}>{e.notes.category}</Text>
      </View>
    </View>
  )
}

export default function AppsPage() {
  const t = useTheme()
  const { data, launch } = useWelcome()
  const [selectedId, setSelectedId] = useState<string | null>(null)
  const [query, setQuery] = useState('')
  const [status, setStatus] = useState<{ id: string; ok: boolean; text: string } | null>(null)

  const entries = useMemo<Entry[]>(() => {
    const real = data.apps ?? []
    const out: Entry[] = []
    appNotes.forEach((n) => {
      const app = real.find((a) => a.id === n.id)
      if (app) out.push({ notes: n, app })
    })
    return out
  }, [data.apps])
  const q = query.trim().toLowerCase()
  const filtered = q ? entries.filter((e) => `${e.app.name} ${e.notes.category} ${e.app.comment}`.toLowerCase().includes(q)) : entries
  const current = entries.find((e) => e.notes.id === selectedId) ?? entries[0]

  async function open(e: Entry) {
    try {
      await launch(e.notes.id)
      setStatus({ id: e.notes.id, ok: true, text: `Se abrió ${e.app.name}.` })
    } catch (err) {
      setStatus({ id: e.notes.id, ok: false, text: (err as Error).message })
    }
  }

  return (
    <Page footer={<StepFooter />}>
      <PageHeader
        eyebrow="Paso 3 · Aplicaciones" title="Una app para cada cosa"
        lead="Estas son las aplicaciones de DylanOS que hay instaladas en este equipo. Selecciona una para ver para qué sirve y un consejo de uso."
      />
      {data.apps === null ? (
        <Text size={13} color={t.dim}>Leyendo las aplicaciones instaladas…</Text>
      ) : entries.length === 0 ? (
        <View pad={18} radius={14} bg={t.surface} borderW={1} borderColor={t.border}>
          <Text size={13} lh={1.5} color={t.dim}>
            No se encontró ninguna entrada .desktop de DylanOS en este sistema. Welcome solo muestra lo que está instalado.
          </Text>
        </View>
      ) : (
        <View dir="row" gap={28} align="start" wrap>
          <View w={290} gap={10}>
            <View dir="row" align="center" gap={8} h={36} pad={[0, 12]} radius={10} bg={t.field} borderW={1} borderColor={t.border}>
              <Icon name="search" size={16} color={t.dim} />
              <Input value={query} onChange={(e) => setQuery(e.value)} placeholder="Buscar aplicación" flex={1} size={13} color={t.text} placeholderColor={t.muted} />
            </View>
            <View gap={2}>
              {filtered.map((e) => (
                <Row key={e.notes.id} e={e} selected={e.notes.id === current?.notes.id} onClick={() => setSelectedId(e.notes.id)} />
              ))}
              {filtered.length === 0 && <View pad={[16, 10]}><Text size={13} color={t.dim}>{`Ninguna aplicación coincide con «${query}».`}</Text></View>}
            </View>
          </View>
          {current && (
            <View key={current.notes.id} flex={1} minW={300} anim={{ opacity: [0, 1], ty: [8, 0], dur: 240 }}>
              <View dir="row" gap={20} align="start" pad={[0, 0, 22, 0]}>
                <AppIcon app={current.app} notes={current.notes} size={72} />
                <View flex={1} gap={4}>
                  <Text size={22} weight={680} color={t.text}>{current.app.name ?? current.notes.id}</Text>
                  <Text size={14} lh={1.5} color={t.dim}>{current.app.comment ?? current.app.genericName ?? ''}</Text>
                  <View dir="row" wrap gap={6} m={[6, 0, 0, 0]}>
                    <Tag label={current.notes.category} />
                    {current.notes.inDock && <Tag label="En el dock" />}
                    {current.notes.thirdParty && <Tag label="Incluida de terceros" muted />}
                  </View>
                </View>
              </View>
              <Fact label="Función principal" text={current.notes.mainFunction} />
              <Fact label="Consejo" text={current.notes.tip} accent icon />
              <View dir="row" gap={16} pad={[16, 0]} align="start">
                <View abs bottom={0} left={0} right={0} h={1} bg={t.border} />
                <View w={150}><Text size={13} weight={560} color={t.dim}>Desde la terminal</Text></View>
                <View pad={[3, 8]} radius={6} bg={t.field} borderW={1} borderColor={t.border} flex={1}>
                  <Text size={12} mono color={t.text}>{cleanExec(current.app.exec)}</Text>
                </View>
              </View>
              <View dir="row" align="center" gap={14} wrap m={[20, 0, 0, 0]}>
                <Button variant="ghost" icon="play" onClick={() => open(current)}>{`Abrir ${(current.app.name ?? '').replace('DylanOS ', '')}`}</Button>
                {status && status.id === current.notes.id && (
                  <Text size={12.5} color={status.ok ? t.dim : brand.focus}>{status.text}</Text>
                )}
              </View>
            </View>
          )}
        </View>
      )}
    </Page>
  )
}

function Tag({ label, muted }: { label: string; muted?: boolean }) {
  return <Badge label={label} tone={muted ? 'neutral' : 'accent'} />
}

function Fact({ label, text, accent, icon }: { label: string; text: string; accent?: boolean; icon?: boolean }) {
  const t = useTheme()
  return (
    <View dir="row" gap={16} pad={[16, 0]} align="start">
      <View abs bottom={0} left={0} right={0} h={1} bg={t.border} />
      <View w={150} dir="row" align="center" gap={6}>
        {icon && <Icon name="sparkles" size={15} color={t.accentText} />}
        <Text size={13} weight={560} color={accent ? t.accentText : t.dim}>{label}</Text>
      </View>
      <Text size={13} lh={1.55} color={t.text} flex={1}>{text}</Text>
    </View>
  )
}
