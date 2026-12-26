import type { ReactNode } from 'react'
import { Img, Text, View } from '../host/primitives'
import { assetPath } from '../host/native'
import type { TourId } from '../data/types'
import { brand, useAppearance } from '../theme/theme'
import { Icon } from './controls'

// Ilustración del escritorio Crimson con los recursos del prototipo (fondo
// oficial, logo e iconos de las apps). Cada zona se dibuja con primitivas y se
// resalta según el tema del recorrido.
export const MOCK_W = 500
export const MOCK_H = 312

const dock = ['explorer', 'configuration', 'store', 'console', 'calculator', 'process'] as const
const dockIcons: Record<(typeof dock)[number], string> = {
  explorer: 'icons/explorer.svg', configuration: 'icons/configuration.svg', store: 'icons/store.svg',
  console: 'icons/console.svg', calculator: 'icons/calculator.svg', process: 'icons/process.svg',
}

const glass = 'rgba(14,10,12,0.86)'
const line = 'rgba(255,255,255,0.12)'

function Ring({ x, y, w, h, r = 8 }: { x: number; y: number; w: number; h: number; r?: number }) {
  return (
    <View
      abs left={x} top={y} w={w} h={h} radius={r} borderW={1.5} borderColor={brand.focus} pointer="none"
      anim={{ opacity: [0.35, 1], loop: true, dur: 900, ease: 'inout' }}
    />
  )
}

function Mini({ x, y, w, h, title, children, hot }: { x: number; y: number; w: number; h: number; title: string; children: ReactNode; hot?: boolean }) {
  return (
    <View
      abs left={x} top={y} w={w} h={h} radius={9} bg="rgba(34,22,24,0.95)" bg2="rgba(16,12,13,0.97)" borderW={1}
      borderColor={hot ? brand.focus : line} overflow="hidden" shadowBlur={14} shadowY={6}
      anim={{ opacity: [0, 1], ty: [6, 0], dur: 240 }}
    >
      <View dir="row" align="center" gap={6} h={16} pad={[0, 6]} borderW={0}>
        <View dir="row" gap={3}>
          <View w={5} h={5} radius={3} bg="#ff5f57" />
          <View w={5} h={5} radius={3} bg="#febc2e" />
          <View w={5} h={5} radius={3} bg="#28c840" />
        </View>
        <Text size={8} weight={600} color="#f4f1f1">{title}</Text>
      </View>
      <View flex={1} dir="row">{children}</View>
    </View>
  )
}

function Sidebar({ items, sel }: { items: string[]; sel: number }) {
  return (
    <View w={92} bg="rgba(0,0,0,0.22)" pad={5} gap={2}>
      {items.map((s, i) => (
        <View key={s} pad={[2, 4]} radius={3} bg={i === sel ? 'rgba(220,20,60,0.4)' : 'rgba(0,0,0,0)'}>
          <Text size={7.5} color={i === sel ? '#ffffff' : 'rgba(255,255,255,0.75)'}>{s}</Text>
        </View>
      ))}
    </View>
  )
}

export default function DesktopMock({ focus }: { focus: TourId }) {
  const appearance = useAppearance()
  return (
    <View w={MOCK_W} h={MOCK_H} radius={16} overflow="hidden" borderW={1} borderColor="rgba(255,255,255,0.14)" shadowBlur={22} shadowY={10}>
      <Img abs left={0} top={0} w={MOCK_W} h={MOCK_H} src={assetPath(`wallpapers/${appearance}.png`)} fit="cover" />
      <View abs left={0} top={0} w={MOCK_W} h={MOCK_H} bg="rgba(0,0,0,0.18)" pointer="none" />

      {/* Barra superior */}
      <View abs left={0} right={0} top={0} h={22} dir="row" align="center" gap={8} pad={[0, 8]} bg="rgba(10,10,10,0.66)">
        <Img src={assetPath('logo.png')} w={12} h={12} fit="contain" />
        <Text size={9} weight={650} color="#f4f1f1">
          {focus === 'files' ? 'DylanOS Explorer' : focus === 'settings' ? 'DylanOS Configuration' : 'DylanOS Welcome'}
        </Text>
        <Text size={9} color="rgba(255,255,255,0.6)">Archivo · Editar · Ver · Ventana</Text>
        <View grow={1} />
        <Icon name="wifi" size={10} color="#f4f1f1" />
        <Icon name="search" size={10} color="#f4f1f1" />
        <Icon name="sliders" size={10} color="#f4f1f1" />
        <Text size={9} color="#f4f1f1">9:41</Text>
      </View>

      {focus === 'desktop' && <Ring x={0} y={0} w={MOCK_W} h={22} r={0} />}
      {focus === 'menu' && (
        <>
          <Ring x={3} y={3} w={16} h={16} r={5} />
          <Ring x={436} y={3} w={16} h={16} r={5} />
          <View abs left={8} top={26} w={120} pad={6} gap={2} radius={9} bg={glass} borderW={1} borderColor={brand.focus}
                anim={{ opacity: [0, 1], ty: [6, 0], dur: 240 }}>
            {['Desarrollo', 'Internet', 'Oficina', 'Sistema', 'Utilidades'].map((c, i) => (
              <View key={c} dir="row" align="center" pad={[3, 5]} radius={4} bg={i === 0 ? 'rgba(220,20,60,0.35)' : 'rgba(0,0,0,0)'}>
                <Text size={8.5} color="#f4f1f1" flex={1}>{c}</Text>
                <Icon name="chevronRight" size={9} color="#f4f1f1" />
              </View>
            ))}
          </View>
          <View abs left={130} top={96} w={240} dir="row" align="center" gap={6} pad={[8, 10]} radius={10} bg={glass} borderW={1}
                borderColor={brand.focus} shadowBlur={14} shadowY={6} anim={{ opacity: [0, 1], ty: [6, 0], dur: 260, delay: 80 }}>
            <Icon name="search" size={12} color="#f4f1f1" />
            <Text size={8.5} color="rgba(255,255,255,0.6)" flex={1}>Buscar apps, proyectos y cálculos</Text>
            <Kbd2 keys={['Ctrl', 'Espacio']} />
          </View>
        </>
      )}
      {focus === 'control' && (
        <>
          <Ring x={420} y={3} w={16} h={16} r={5} />
          <View abs right={8} top={26} w={168} pad={7} gap={5} radius={9} bg={glass} borderW={1} borderColor={brand.focus}
                shadowBlur={14} shadowY={6} anim={{ opacity: [0, 1], ty: [6, 0], dur: 240 }}>
            <View dir="row" gap={4}>
              <Tile icon="wifi" label="Wi-Fi" on />
              <Tile icon="bluetooth" label="Bluetooth" on />
            </View>
            <View dir="row" gap={4}>
              <Tile icon="bell" label="No molestar" />
              <Tile icon="moon" label="Modo oscuro" on />
            </View>
            <Slider icon="sun" pct={0.7} />
            <Slider icon="play" pct={0.45} />
            <View dir="row" align="center" gap={5} pad={5} radius={6} bg="rgba(220,20,60,0.18)">
              <Icon name="gamepad" size={11} color="#f4f1f1" />
              <Text size={8} color="#f4f1f1">Gaming · Sin perfil</Text>
            </View>
          </View>
        </>
      )}
      {focus === 'files' && (
        <Mini x={60} y={44} w={310} h={180} title="Inicio" hot>
          <Sidebar items={['Inicio', 'Escritorio', 'Documentos', 'Descargas', 'Papelera']} sel={0} />
          <View flex={1} grid={3} gap={6} pad={8}>
            {['Documentos', 'Descargas', 'Imágenes', 'Música', 'Proyectos', 'Vídeos'].map((f) => (
              <View key={f} align="center" gap={2}>
                <Img src={assetPath('icons/explorer.svg')} w={22} h={22} fit="contain" />
                <Text size={6.5} color="rgba(255,255,255,0.8)">{f}</Text>
              </View>
            ))}
          </View>
        </Mini>
      )}
      {focus === 'settings' && (
        <Mini x={80} y={40} w={320} h={190} title="Configuración" hot>
          <Sidebar items={['Sistema', 'Red', 'Bluetooth', 'Personalización', 'Pantalla', 'Sonido', 'Energía']} sel={3} />
          <View flex={1} gap={5} pad={8}>
            <Text size={9} weight={650} color="#f4f1f1">Personalización</Text>
            <Row label="Crimson Glass" on />
            <Row label="Modo oscuro" on />
            <Row label="Fondo de escritorio" />
          </View>
        </Mini>
      )}
      {focus === 'windows' && (
        <>
          <Mini x={150} y={80} w={240} h={140} title="DylanOS Explorer">
            <View flex={1} grid={2} gap={6} pad={8}>
              {['Proyectos', 'Música'].map((f) => (
                <View key={f} align="center" gap={2}>
                  <Img src={assetPath('icons/explorer.svg')} w={22} h={22} fit="contain" />
                  <Text size={6.5} color="rgba(255,255,255,0.8)">{f}</Text>
                </View>
              ))}
            </View>
          </Mini>
          <Mini x={40} y={44} w={230} h={120} title="DylanOS Console" hot>
            <View pad={8}><Text size={8} mono color="#ff8aa0">$ neofetch</Text></View>
          </Mini>
          <View abs right={10} top={34} gap={4} anim={{ opacity: [0, 1], dur: 260, delay: 120 }}>
            {['Escritorio 1', 'Escritorio 2'].map((d, i) => (
              <View key={d} w={64} h={36} radius={5} bg="rgba(14,10,12,0.7)" borderW={1} borderColor={i === 0 ? brand.crimson : line} justify="end" align="center" pad={[0, 0, 2, 0]}>
                <Text size={6} color="#f4f1f1">{d}</Text>
              </View>
            ))}
          </View>
        </>
      )}

      {/* Dock */}
      <View abs bottom={12} dir="row" align="center" gap={7} pad={[5, 9]} radius={13} bg="rgba(40,30,34,0.78)" bg2="rgba(14,10,12,0.8)"
            borderW={1} borderColor="rgba(255,255,255,0.14)" specular specularColor="rgba(255,255,255,0.5)">
        {dock.map((d) => (
          <View key={d}>
            <Img src={assetPath(dockIcons[d])} w={24} h={24} fit="contain" />
            {((focus === 'files' && d === 'explorer') || (focus === 'settings' && d === 'configuration')) && (
              <View abs bottom={-4} left={10} w={4} h={4} radius={2} bg={brand.crimson} />
            )}
          </View>
        ))}
        <View w={1} h={20} bg="rgba(255,255,255,0.18)" />
        <Icon name="trash" size={14} color="rgba(255,255,255,0.75)" />
      </View>
      {focus === 'desktop' && <Ring x={142} y={MOCK_H - 48} w={216} h={38} r={13} />}
    </View>
  )
}

function Kbd2({ keys }: { keys: string[] }) {
  return (
    <View dir="row" gap={3}>
      {keys.map((k) => (
        <View key={k} h={13} pad={[0, 4]} radius={3} bg="rgba(255,255,255,0.1)" borderW={1} borderColor="rgba(255,255,255,0.2)" align="center" justify="center">
          <Text size={6.5} mono color="#fff">{k}</Text>
        </View>
      ))}
    </View>
  )
}

function Tile({ icon, label, on }: { icon: 'wifi' | 'bluetooth' | 'bell' | 'moon'; label: string; on?: boolean }) {
  return (
    <View flex={1} dir="row" align="center" gap={4} pad={5} radius={6} bg="rgba(255,255,255,0.07)">
      <Icon name={icon} size={11} color={on ? '#ff6b86' : '#f4f1f1'} />
      <Text size={7.5} color="#f4f1f1" nowrap>{label}</Text>
    </View>
  )
}

function Slider({ icon, pct }: { icon: 'sun' | 'play'; pct: number }) {
  return (
    <View dir="row" align="center" gap={5} pad={[3, 5]} radius={6} bg="rgba(255,255,255,0.07)">
      <Icon name={icon} size={10} color="#f4f1f1" />
      <View flex={1} h={3} radius={2} bg="rgba(255,255,255,0.15)" overflow="hidden">
        <View h={3} w={90 * pct} bg={brand.crimson} />
      </View>
    </View>
  )
}

function Row({ label, on }: { label: string; on?: boolean }) {
  return (
    <View dir="row" align="center" pad={[4, 5]} radius={4} bg="rgba(255,255,255,0.05)">
      <Text size={7.5} color="#f4f1f1" flex={1}>{label}</Text>
      {on ? <View w={14} h={8} radius={4} bg={brand.crimson} /> : <Icon name="chevronRight" size={9} color="#f4f1f1" />}
    </View>
  )
}
