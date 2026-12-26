import { Glyph, Text, View } from '../host/primitives'
import { Button, Icon, Switch } from '../components/controls'
import { Page, StepFooter } from '../components/Page'
import { realSummary } from './PackagesPage'
import { packageDefs } from '../data/packages'
import { useWelcome } from '../state/WelcomeContext'
import { brand, useTheme } from '../theme/theme'

function Mark() {
  return (
    <View w={112} h={112} align="center" justify="center" anim={{ opacity: [0, 1], scale: [0.8, 1], dur: 600 }}>
      <View abs left={0} top={0} right={0} bottom={0} radius={56} borderW={4} borderColor="rgba(255,255,255,0.12)" />
      <View abs left={0} top={0} right={0} bottom={0}>
        <Draw d="M60 8a52 52 0 1 1-0.01 0" size={112} w={4} color={brand.crimson} delay={0} dur={900} />
        <Draw d="M40 61l14 14 27-30" size={112} w={6} color="#f4f1f1" delay={700} dur={420} />
      </View>
    </View>
  )
}

function Draw({ d, size, w, color, delay, dur }: { d: string; size: number; w: number; color: string; delay: number; dur: number }) {
  return <Glyph abs left={0} top={0} d={d} size={size} vb={120} strokeW={w} color={color} dash={1} anim={{ dash: [0, 1], dur, delay }} w={size} h={size} />
}

export default function FinishPage() {
  const t = useTheme()
  const { packageChoice, appearance, goTo, data, finish, showAtLogin, setShowAtLogin, launch } = useWelcome()
  const pkg = packageDefs.find((p) => p.id === packageChoice)
  const real = pkg ? data.packages[pkg.id] : undefined
  const rows = [
    { label: 'Paquete adicional', value: pkg ? pkg.name : packageChoice === 'none' ? 'Ninguno' : 'Sin elegir', step: 'packages' as const },
    { label: 'Apariencia', value: appearance === 'dark' ? 'Oscura' : 'Clara', step: 'tour' as const },
    { label: 'Crimson Glass', value: data.system ? (data.system.crimsonGlass ? 'Activo' : 'No activo') : '…', step: 'tour' as const },
  ]
  return (
    <Page footer={<StepFooter hideNext />}>
      <View maxW={520} self="center" align="center" pad={[8, 0, 0, 0]}>
        <Mark />
        <View m={[14, 0, 0, 0]} anim={{ opacity: [0, 1], ty: [10, 0], dur: 500, delay: 500 }}>
          <Text size={32} weight={720} spacing={-0.6} color={t.text}>Todo listo</Text>
        </View>
        <View m={[8, 0, 0, 0]} anim={{ opacity: [0, 1], ty: [10, 0], dur: 500, delay: 580 }}>
          <Text size={14} color={t.dim} textAlign="center">
            {data.system?.user ? `${data.system.user}, DylanOS está configurado a tu gusto.` : 'DylanOS está configurado a tu gusto.'}
          </Text>
        </View>

        <View self="stretch" m={[24, 0, 0, 0]} anim={{ opacity: [0, 1], ty: [10, 0], dur: 500, delay: 660 }}>
          <View h={1} bg={t.border} />
          {rows.map((r) => (
            <View key={r.label} dir="row" align="center" gap={14} pad={[11, 4]}>
              <View abs left={0} right={0} bottom={0} h={1} bg={t.border} />
              <Text size={13.5} color={t.dim} flex={1}>{r.label}</Text>
              <Text size={13.5} weight={600} color={t.text}>{r.value}</Text>
              <Link label="Cambiar" onClick={() => goTo(r.step)} />
            </View>
          ))}
        </View>

        {pkg && (
          <View self="stretch" m={[18, 0, 0, 0]} pad={[14, 16]} radius={14} bg={t.surface} borderW={1} borderColor={t.border} gap={8}
                anim={{ opacity: [0, 1], ty: [10, 0], dur: 500, delay: 720 }}>
            <View dir="row" align="center" gap={12}>
              <View w={34} h={34} radius={10} align="center" justify="center" bg={t.accentSoft}><Icon name={pkg.icon} size={18} color={t.accentText} /></View>
              <View flex={1}>
                <Text size={13.5} weight={600} color={t.text}>{`${pkg.name} guardado`}</Text>
                <Text size={12} color={t.dim}>{`${realSummary(real).size} · ${realSummary(real).detail}`}</Text>
              </View>
            </View>
            <Text size={12} lh={1.5} color={t.dim}>
              Tu elección queda en ~/.local/state/dylanos/welcome.state. Esta versión no instala paquetes: puedes hacerlo desde DylanOS Store.
            </Text>
            <View self="start"><Button variant="ghost" icon="grid" onClick={() => launch('org.dylanos.store').catch(() => {})}>Abrir DylanOS Store</Button></View>
          </View>
        )}

        <View self="stretch" m={[18, 0, 24, 0]} anim={{ opacity: [0, 1], ty: [10, 0], dur: 500, delay: 780 }}>
          <Switch label="Mostrar DylanOS Welcome al iniciar sesión" description="Puedes abrirlo cuando quieras desde el menú de aplicaciones"
                  checked={showAtLogin} onChange={setShowAtLogin} />
        </View>
        <View anim={{ opacity: [0, 1], ty: [10, 0], dur: 500, delay: 840 }}>
          <Button iconEnd="arrowRight" onClick={finish} big>Explorar DylanOS</Button>
        </View>
      </View>
    </Page>
  )
}

function Link({ label, onClick }: { label: string; onClick: () => void }) {
  return (
    <View focusable onClick={onClick} pad={[2, 4]} radius={6}>
      <Text size={12.5} weight={550} color={brand.focus}>{label}</Text>
    </View>
  )
}
