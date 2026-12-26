import { Text, View } from '../host/primitives'
import { Icon, PageHeader } from '../components/controls'
import { formatBytes } from '../components/format'
import { Page, StepFooter } from '../components/Page'
import { packageDefs } from '../data/packages'
import type { PackageDef, PackageReal } from '../data/types'
import { useWelcome } from '../state/WelcomeContext'
import { brand, usePress, useTheme } from '../theme/theme'

function Check({ on, size = 22 }: { on: boolean; size?: number }) {
  const t = useTheme()
  return (
    <View w={size} h={size} radius={size / 2} align="center" justify="center" bg={on ? brand.crimson : 'rgba(0,0,0,0)'}
          borderW={on ? 0 : 1.5} borderColor={t.borderStrong} scale={on ? 1.08 : 1} transition={180}>
      {on && <Icon name="check" size={size - 8} color="#fff" strokeW={3} />}
    </View>
  )
}

/** Datos reales de dpkg y apt-get -s para un paquete. */
export function realSummary(r: PackageReal | undefined): { size: string; detail: string } {
  if (!r) return { size: 'Calculando…', detail: 'Consultando dpkg y APT' }
  if (!r.available) return { size: 'No disponible', detail: r.message ?? 'Sin lista de paquetes' }
  const installed = `${r.installed}/${r.total} instalados`
  if (r.missing === 0) return { size: 'Ya instalado', detail: installed }
  if (r.apt === 'sin-catalogo') return { size: 'Sin catálogo APT', detail: `${installed} · actualiza las listas de APT para ver el tamaño` }
  if (r.apt === 'error') return { size: 'No calculado', detail: `${installed} · ${r.message ?? 'APT no respondió'}` }
  return { size: `${formatBytes(r.downloadBytes)} de descarga`, detail: `${formatBytes(r.diskBytes)} en disco · ${r.toInstall} paquetes por instalar · ${installed}` }
}

function Card({ def, selected, real, onClick }: { def: PackageDef; selected: boolean; real: PackageReal | undefined; onClick: () => void }) {
  const t = useTheme()
  const p = usePress()
  const sum = realSummary(real)
  return (
    <View
      flex={1} minW={200} gap={4} pad={20} radius={18} bg={selected ? 'rgba(220,20,60,0.16)' : p.hover ? t.surfaceHover : t.surface}
      borderW={selected ? 2 : 1} borderColor={selected ? brand.crimson : p.hover ? t.borderStrong : t.border}
      shadowBlur={selected ? 18 : 0} shadowY={8} shadowColor="rgba(220,20,60,0.25)" ty={p.hover && !selected ? -2 : 0}
      transition={180} focusable onClick={onClick} {...p.bind}
    >
      <View abs right={16} top={16}><Check on={selected} /></View>
      <View w={52} h={52} radius={14} align="center" justify="center" m={[0, 0, 10, 0]} bg="rgba(220,20,60,0.5)" bg2="#0a0a0a" grad="radial" glowY={0} glowR={1} borderW={1} borderColor="#2e2736">
        <Icon name={def.icon} size={28} color="#fff" />
      </View>
      <Text size={16} weight={680} color={t.text}>{def.name}</Text>
      <Text size={12} weight={560} color={t.accentText}>{def.tagline}</Text>
      <View m={[6, 0, 0, 0]}><Text size={13} lh={1.5} color={t.dim}>{def.description}</Text></View>
      <View gap={5} m={[12, 0, 16, 0]}>
        {def.highlights.map((h) => (
          <View key={h} dir="row" align="center" gap={7}>
            <Icon name="check" size={13} color={t.accentText} strokeW={2.4} />
            <Text size={12.5} color={t.text}>{h}</Text>
          </View>
        ))}
      </View>
      <View grow={1} />
      <View gap={2} pad={[12, 0, 0, 0]}>
        <View abs top={0} left={0} right={0} h={1} bg={t.border} />
        <View dir="row" align="center" gap={6}>
          <Icon name="download" size={14} color={t.text} />
          <Text size={12.5} weight={600} color={t.text}>{sum.size}</Text>
        </View>
        <Text size={11} color={t.muted}>{sum.detail}</Text>
      </View>
    </View>
  )
}

export default function PackagesPage() {
  const t = useTheme()
  const { packageChoice, choosePackage, data } = useWelcome()
  const none = packageChoice === 'none'
  const pn = usePress()
  const selected = packageDefs.find((p) => p.id === packageChoice)
  const real = selected ? data.packages[selected.id] : undefined

  return (
    <Page footer={<StepFooter nextLabel={packageChoice === null ? 'Continuar sin paquete' : 'Continuar'} />}>
      <PageHeader
        eyebrow="Paso 5 · Paquetes" title="¿Para qué vas a usar DylanOS?"
        lead="Añade un paquete con las herramientas de tu campo. Los tamaños son los que APT calcula ahora mismo en este equipo."
      />
      <View dir="row" wrap gap={14} align="stretch">
        {packageDefs.map((p) => (
          <Card key={p.id} def={p} real={data.packages[p.id]} selected={packageChoice === p.id}
                onClick={() => choosePackage(packageChoice === p.id ? null : p.id)} />
        ))}
      </View>

      <View
        dir="row" align="center" gap={14} m={[12, 0, 0, 0]} pad={[14, 52, 14, 18]} radius={14}
        borderW={1} borderColor={none ? brand.crimson : t.borderStrong} bg={none ? 'rgba(220,20,60,0.08)' : pn.hover ? t.surface : 'rgba(0,0,0,0)'}
        transition={180} focusable onClick={() => choosePackage(none ? null : 'none')} {...pn.bind}
      >
        <Icon name="ban" size={18} color={t.dim} />
        <View flex={1}>
          <Text size={13.5} weight={600} color={t.text}>Prefiero no instalar ninguno</Text>
          <Text size={12} color={t.dim}>DylanOS ya incluye todo lo necesario para el día a día.</Text>
        </View>
        <View abs right={16} top={14}><Check on={none} size={20} /></View>
      </View>

      <View m={[18, 0, 0, 0]} minH={110}>
        {selected ? (
          <View key={selected.id} anim={{ opacity: [0, 1], ty: [6, 0], dur: 240 }}>
            <View dir="row" wrap justify="between" gap={8} m={[0, 0, 10, 0]}>
              <Text size={15} weight={650} color={t.text}>{`Incluye ${selected.name}`}</Text>
              <Text size={12} color={t.dim}>{realSummary(real).detail}</Text>
            </View>
            <View grid={3} colGap={16}>
              {selected.components.map((c) => (
                <View key={c.name} pad={[10, 12, 10, 0]} gap={1}>
                  <View abs left={0} right={0} top={0} h={1} bg={t.border} />
                  <Text size={13} weight={600} color={t.text}>{c.name}</Text>
                  <Text size={12} color={t.dim}>{c.detail}</Text>
                </View>
              ))}
            </View>
            {selected.profiles && (
              <View dir="row" wrap align="center" gap={6} m={[12, 0, 0, 0]}>
                <Text size={12} color={t.dim}>Perfiles disponibles</Text>
                {selected.profiles.map((pr) => (
                  <View key={pr} h={20} pad={[0, 9]} radius={10} bg={t.surfaceStrong} align="center" justify="center"><Text size={12} color={t.text}>{pr}</Text></View>
                ))}
              </View>
            )}
            {real?.unavailable && real.unavailable.length > 0 && real.apt === 'ok' && (
              <View m={[10, 0, 0, 0]}>
                <Text size={11.5} color={t.muted}>{`Sin candidato en APT: ${real.unavailable.join(', ')}`}</Text>
              </View>
            )}
          </View>
        ) : (
          <View dir="row" align="center" gap={8} pad={[14, 0]}>
            <Icon name="info" size={16} color={t.dim} />
            <Text size={13} color={t.dim} flex={1}>
              {none ? 'Sin paquetes adicionales. Podrás añadirlos después desde DylanOS Store o Configuration.' : 'Selecciona un paquete para ver todo lo que incluye, o continúa sin ninguno.'}
            </Text>
          </View>
        )}
      </View>
      <View m={[8, 0, 0, 0]}>
        <Text size={11.5} color={t.muted}>Esta versión guarda tu elección pero no instala nada por sí sola.</Text>
      </View>
    </Page>
  )
}
