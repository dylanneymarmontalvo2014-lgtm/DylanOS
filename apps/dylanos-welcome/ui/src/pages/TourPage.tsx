import { useEffect, useState } from 'react'
import { Text, View } from '../host/primitives'
import DesktopMock, { MOCK_W } from '../components/DesktopMock'
import { Icon, Kbd, PageHeader, Segmented } from '../components/controls'
import { Page, StepFooter } from '../components/Page'
import { tourTopics } from '../data/tour'
import type { TourId } from '../data/types'
import { useWelcome } from '../state/WelcomeContext'
import { accentA, brand, usePress, useTheme } from '../theme/theme'

function Tab({ icon, title, active, onClick }: { icon: (typeof tourTopics)[number]['icon']; title: string; active: boolean; onClick: () => void }) {
  const t = useTheme()
  const p = usePress()
  return (
    <View
      align="center" gap={6} pad={[10, 6, 9, 6]} radius={10} bg={active ? t.surfaceStrong : p.hover ? t.surface : 'rgba(0,0,0,0)'}
      borderW={active ? 1 : 0} borderColor={brand.crimson} transition={140} focusable onClick={onClick} {...p.bind}
    >
      <View w={32} h={32} radius={9} align="center" justify="center" bg={active ? accentA(0.22) : t.surfaceStrong} transition={180}>
        <Icon name={icon} size={18} color={active ? t.accentText : t.dim} />
      </View>
      <Text size={12} weight={550} color={active ? t.text : t.dim} textAlign="center">{title}</Text>
    </View>
  )
}

function TryIt({ topic }: { topic: TourId }) {
  const t = useTheme()
  const { appearance, setAppearance, data } = useWelcome()
  if (topic !== 'desktop' && topic !== 'control') return null
  return (
    <View m={[16, 0, 0, 0]} pad={14} gap={10} radius={14} bg={t.surface} borderW={1} borderColor={t.border}>
      <Text size={11} weight={650} spacing={0.7} upper color={t.muted}>Pruébalo · Apariencia del sistema</Text>
      <Segmented
        value={appearance} onChange={setAppearance}
        options={[{ value: 'dark', label: 'Oscuro', icon: 'moon' }, { value: 'light', label: 'Claro', icon: 'sun' }]}
      />
      <Text size={11.5} color={t.dim}>
        {data.system?.colorScheme ? `Esquema actual: ${data.system.colorScheme}. ` : ''}Se aplica con plasma-apply-colorscheme.
      </Text>
    </View>
  )
}

export default function TourPage() {
  const t = useTheme()
  const [active, setActive] = useState(0)
  const topic = tourTopics[active]
  useEffect(() => {
    ;(globalThis as any).__tour = setActive
  }, [])
  return (
    <Page footer={<StepFooter />}>
      <PageHeader
        eyebrow="Paso 2 · Conoce DylanOS" title="Tu nuevo escritorio, por partes"
        lead="Elige un tema para ver dónde está y cómo se usa. La ilustración resalta la zona de la pantalla de la que hablamos."
      />
      <View grid={6} gap={4} pad={4} radius={14} bg={t.field} borderW={1} borderColor={t.border}>
        {tourTopics.map((tp, i) => (
          <Tab key={tp.id} icon={tp.icon} title={tp.title} active={i === active} onClick={() => setActive(i)} />
        ))}
      </View>
      <View dir="row" gap={28} m={[22, 0, 0, 0]} align="start" wrap>
        <View key={`v-${topic.id}`} w={MOCK_W} anim={{ opacity: [0, 1], ty: [8, 0], dur: 240 }}>
          <DesktopMock focus={topic.id} />
        </View>
        <View key={`c-${topic.id}`} flex={1} minW={260} gap={0} anim={{ opacity: [0, 1], ty: [8, 0], dur: 240, delay: 60 }}>
          <Text size={19} weight={660} color={t.text}>{topic.title}</Text>
          <View m={[6, 0, 0, 0]}><Text size={13} lh={1.55} color={t.dim}>{topic.lead}</Text></View>
          <View m={[16, 0, 0, 0]} gap={10}>
            {topic.points.map((pt) => (
              <View key={pt} dir="row" gap={10} align="start">
                <View w={6} h={6} radius={3} bg={brand.crimson} m={[7, 0, 0, 2]} />
                <Text size={13} lh={1.5} color={t.text} flex={1}>{pt}</Text>
              </View>
            ))}
          </View>
          <View dir="row" wrap align="center" gap={10} m={[18, 0, 0, 0]} pad={[16, 0, 0, 0]}>
            <View abs top={0} left={0} right={0} h={1} bg={t.border} />
            <Text size={12.5} color={t.dim}>{topic.howTo.label}</Text>
            {topic.howTo.keys && <Kbd keys={topic.howTo.keys} />}
            {topic.howTo.command && (
              <View pad={[3, 8]} radius={6} bg={t.field} borderW={1} borderColor={t.border}>
                <Text size={12} mono color={t.text}>{topic.howTo.command}</Text>
              </View>
            )}
          </View>
          <TryIt topic={topic.id} />
          <View m={[14, 0, 0, 0]}><SwitchNote /></View>
        </View>
      </View>
    </Page>
  )
}

// Crimson Glass solo puede aplicarse (no apagarse) desde Configuration: aquí se informa su estado real.
function SwitchNote() {
  const t = useTheme()
  const { data } = useWelcome()
  const cg = data.system?.crimsonGlass
  return (
    <View dir="row" align="center" gap={8}>
      <View w={8} h={8} radius={4} bg={cg ? '#28c840' : t.muted} />
      <Text size={12} color={t.dim}>
        {cg === undefined ? 'Leyendo el estado de Crimson Glass…' : cg ? 'Crimson Glass está activo en esta sesión.' : 'Crimson Glass no está activo; se aplica desde Configuration → Personalización.'}
      </Text>
    </View>
  )
}

