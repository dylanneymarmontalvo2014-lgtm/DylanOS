// Panel principal: la composición de la referencia con funciones de Linux/DylanOS.
import { Img, Text, View } from '../host/primitives'
import { Glass, Icon, Round, Slider, Solid } from '../components/ui'
import { c, usePress } from '../theme'
import { useStore } from '../state/store'
import type { ReactNode } from 'react'

const LEFT = 186
const GAP = 14

function WifiPill() {
  const { s, openSheet, patch, act, ready } = useStore()
  const w = s.wifi
  const p = usePress(!w.available)
  const on = !!(w.available && w.enabled)
  const bubble = usePress(!w.available)
  return (
    <Glass
      w={LEFT} h={70} radius={35} dir="row" align="center" gap={10} pad={[0, 14, 0, 7]} hover={p.hover}
      focusable={w.available} disabled={!w.available} onClick={() => openSheet('wifi')} opacity={w.available || !ready('wifi') ? 1 : 0.5} {...p.bind}
    >
      <Glass
        kind="button" w={56} h={56} radius={28} align="center" justify="center" active={on} hover={bubble.hover} down={bubble.down}
        disabled={!w.available} onClick={() => {
          patch('wifi', { enabled: !on })
          act('wifi_power', on ? 'off' : 'on', 'wifi', 1500)
        }} {...bubble.bind}
      >
        <Icon name={on ? 'wifi' : 'wifiOff'} size={28} strokeW={2.3} />
      </Glass>
      <View flex={1} gap={2} align="stretch">
        <Text size={14.5} weight={700} color={c.text} nowrap>Wi-Fi</Text>
        <Text size={11.5} color={c.dim} nowrap ellipsis lines={1}>
          {!ready('wifi') ? '' : !w.available ? 'No detectado' : !on ? 'Desactivado' : w.ssid || 'Sin conexión'}
        </Text>
      </View>
      <Icon name="chevron" size={16} color={c.dim} />
    </Glass>
  )
}

function MediaCard() {
  const { s, act, patch, ready } = useStore()
  const m = s.media
  const pending = !ready('media')
  const control = (action: string) => () => {
    if (action === 'play-pause') patch('media', { playing: !m.playing })
    act('media_control', action, 'media', 400)
  }
  return (
    <Glass flex={1} h={156} radius={22} pad={[14, 14, 10, 14]} justify="between">
      <View dir="row" gap={11} align="center">
        <View w={66} h={66} radius={12} overflow="hidden" bg="#4a0812" bg2="#120204" grad="v" align="center" justify="center"
              shadowBlur={12} shadowY={4} shadowColor="rgba(0,0,0,0.5)">
          {m.available && m.art ? <Img src={m.art} w={66} h={66} fit="cover" /> : <Icon name="nota" size={28} color="rgba(255,255,255,0.75)" />}
        </View>
        <View flex={1} gap={3} align="stretch">
          <Text size={15} weight={700} color={c.text} nowrap ellipsis lines={1}>{pending ? '' : m.available ? m.title || 'Sin título' : 'Sin música'}</Text>
          <Text size={11.5} color={c.dim} nowrap ellipsis lines={1}>{pending ? '' : m.available ? m.artist || m.player || '' : 'Ningún reproductor activo'}</Text>
        </View>
      </View>
      <View dir="row" justify="between" align="center" pad={[0, 6]} opacity={m.available ? 1 : 0.38}>
        <MediaButton disabled={!m.available} onClick={control('previous')}><Solid name="anterior" size={20} /></MediaButton>
        <MediaButton disabled={!m.available} onClick={control('play-pause')} big><Solid name={m.playing ? 'pausa' : 'play'} size={26} /></MediaButton>
        <MediaButton disabled={!m.available} onClick={control('next')}><Solid name="siguiente" size={20} /></MediaButton>
      </View>
    </Glass>
  )
}

function MediaButton({ children, onClick, disabled, big }: { children: ReactNode; onClick: () => void; disabled?: boolean; big?: boolean }) {
  const p = usePress(disabled)
  const size = big ? 42 : 36
  return (
    <View w={size} h={size} radius={size / 2} align="center" justify="center" bg={p.hover ? 'rgba(255,255,255,0.1)' : 'rgba(0,0,0,0)'}
          scale={p.down ? 0.88 : 1} transition={120} focusable={!disabled} disabled={disabled} onClick={onClick} {...p.bind}>
      {children}
    </View>
  )
}

function FocusPill() {
  const { s, openSheet, ready } = useStore()
  const f = s.focus
  const p = usePress(!f.available)
  return (
    <Glass
      flex={1} h={70} radius={35} dir="row" align="center" gap={10} pad={[0, 14, 0, 20]} active={f.active} hover={p.hover} down={p.down}
      focusable={f.available} disabled={!f.available} onClick={() => openSheet('focus')} opacity={f.available || !ready('focus') ? 1 : 0.5} {...p.bind}
    >
      <Solid name="luna" size={30} />
      <View flex={1} align="stretch" gap={1}>
        <Text size={14.5} weight={700} color={c.text} nowrap ellipsis lines={1} textAlign="center">No molestar</Text>
        {f.active && f.until && <Text size={10.5} color="rgba(255,255,255,0.8)" nowrap textAlign="center">Hasta las {f.until}</Text>}
      </View>
      <Icon name="chevron" size={16} color={f.active ? c.text : c.dim} />
    </Glass>
  )
}

function SliderCard({ title, icon, low, high, value, onChange, onCommit, disabled, extra, note }: {
  title: string; icon: ReactNode; low: ReactNode; high: ReactNode; value: number
  onChange: (v: number) => void; onCommit: (v: number) => void; disabled?: boolean; extra?: ReactNode; note?: string
}) {
  return (
    <Glass radius={22} pad={[11, 18, 9, 18]} gap={4}>
      <View dir="row" align="center" gap={10}>
        {icon}
        <Text size={14.5} weight={600} color={c.text}>{title}</Text>
        {note && <Text size={11} color={c.muted} nowrap>{note}</Text>}
      </View>
      <View dir="row" align="center" gap={12}>
        {low}
        <Slider value={value} onChange={onChange} onCommit={onCommit} disabled={disabled} />
        {high}
        {extra}
      </View>
    </Glass>
  )
}

/** Limita las llamadas mientras se arrastra (la última siempre se envía en onCommit). */
function throttled(fn: (v: number) => void, ms: number) {
  let last = 0
  return (v: number) => {
    const now = Date.now()
    if (now - last >= ms) {
      last = now
      fn(v)
    }
  }
}

const brightnessLive = { fn: null as null | ((v: number) => void) }
const volumeLive = { fn: null as null | ((v: number) => void) }

export function MainPanel() {
  const { s, act, patch, openSheet, launch, hold, ready } = useStore()
  const bt = s.bluetooth
  const kc = s.kdeconnect
  const a = s.audio
  const b = s.brightness
  const L = s.launchers
  if (!brightnessLive.fn) brightnessLive.fn = throttled((v) => act('brightness_set', String(v)), 90)
  if (!volumeLive.fn) volumeLive.fn = throttled((v) => act('volume', String(v)), 90)
  const btOn = !!(bt.available && bt.powered)
  const muted = !!a.muted || (a.volume ?? 0) === 0
  return (
    <View gap={GAP}>
      <View dir="row" gap={GAP}>
        <View w={LEFT} gap={16}>
          <WifiPill />
          <View dir="row" justify="center" gap={22}>
            <Round size={70} active={btOn} disabled={!bt.available} onClick={() => openSheet('bluetooth')}>
              <Icon name="bluetooth" size={30} strokeW={2} />
            </Round>
            <Round size={70} active={(kc.devices?.length ?? 0) > 0} disabled={!L.kdeconnect} onClick={() => launch('kdeconnect')}>
              <Icon name="kdeconnect" size={30} strokeW={1.8} />
            </Round>
          </View>
          <View dir="row" justify="center" gap={22}>
            <Round size={70} disabled={!L.mosaico} onClick={() => launch('mosaico')}>
              <Icon name="mosaico" size={28} strokeW={1.8} />
            </Round>
            <Round size={70} disabled={!L.pantalla} onClick={() => launch('pantalla')}>
              <Icon name="proyectar" size={28} strokeW={1.8} />
            </Round>
          </View>
        </View>
        <View flex={1} gap={18}>
          <MediaCard />
          <FocusPill />
        </View>
      </View>

      <SliderCard
        title="Pantalla" icon={<Icon name="sol" size={22} strokeW={1.8} />}
        low={<Icon name="solPeq" size={17} strokeW={1.8} />} high={<Icon name="sol" size={21} strokeW={1.8} />}
        value={b.percent ?? 0} disabled={!b.available} note={b.available || !ready('brightness') ? undefined : 'No disponible'}
        onChange={(v) => {
          hold(true)
          patch('brightness', { percent: v })
          brightnessLive.fn!(Math.max(1, v))
        }}
        onCommit={(v) => {
          hold(false)
          act('brightness_set', String(Math.max(1, v)), 'brightness', 400)
        }}
      />
      <SliderCard
        title="Sonido"
        icon={<Speaker size={22} />}
        low={<MuteButton muted={muted} disabled={!a.available} onClick={() => {
          patch('audio', { muted: !a.muted })
          act('mute', '', 'audio')
        }} />}
        high={<Speaker size={22} />}
        value={a.muted ? 0 : a.volume ?? 0} disabled={!a.available} note={a.available || !ready('audio') ? undefined : 'Sin salida de audio'}
        onChange={(v) => {
          hold(true)
          patch('audio', { volume: v, muted: false })
          volumeLive.fn!(v)
        }}
        onCommit={(v) => {
          hold(false)
          act('volume', String(v), 'audio', 300)
        }}
        extra={
          <Round size={40} disabled={!a.available} onClick={() => openSheet('audio')}>
            <View w={22} h={22}>
              <View abs left={0} top={0}><Icon name="salida" size={22} strokeW={1.8} /></View>
              <View abs left={0} top={0}><Solid name="triangulo" size={22} /></View>
            </View>
          </Round>
        }
      />

      <View dir="row" justify="between" pad={[2, 8, 0, 8]}>
        <Round size={74} active={s.appearance.dark} disabled={!s.appearance.available} onClick={() => {
          const dark = !s.appearance.dark
          patch('appearance', { dark })
          act('appearance_set', dark ? 'dark' : 'light', 'appearance', 1500)
        }}>
          <View w={32} h={32}>
            <View abs left={0} top={0}><Icon name="aro" size={32} strokeW={2} /></View>
            <View abs left={0} top={0}><Solid name="contraste" size={32} /></View>
          </View>
        </Round>
        <Round size={74} disabled={!L.calculadora} onClick={() => launch('calculadora')}>
          <Icon name="calculadora" size={30} strokeW={1.8} />
        </Round>
        <Round size={74} disabled={!L.pomodoro} onClick={() => launch('pomodoro')}>
          <Icon name="temporizador" size={30} strokeW={1.8} />
        </Round>
        <Round size={74} disabled={!L.captura} onClick={() => launch('captura')}>
          <Icon name="captura" size={30} strokeW={1.8} />
        </Round>
      </View>

      <View align="center" pad={[2, 0, 0, 0]}>
        <SettingsPill disabled={!L.configuracion} onClick={() => launch('configuracion')} />
      </View>
    </View>
  )
}

function Speaker({ size }: { size: number }) {
  return (
    <View w={size} h={size}>
      <View abs left={0} top={0}><Solid name="altavoz" size={size} /></View>
      <View abs left={0} top={0}><Icon name="ondas" size={size} strokeW={1.8} /></View>
    </View>
  )
}

function MuteButton({ muted, onClick, disabled }: { muted: boolean; onClick: () => void; disabled?: boolean }) {
  const p = usePress(disabled)
  return (
    <View w={24} h={24} align="center" justify="center" radius={12} bg={p.hover ? 'rgba(255,255,255,0.1)' : 'rgba(0,0,0,0)'}
          focusable={!disabled} disabled={disabled} onClick={onClick} {...p.bind}>
      <View w={18} h={18}>
        <View abs left={0} top={0}><Solid name="altavoz" size={18} /></View>
        {muted && <View abs left={0} top={0}><Icon name="silencioX" size={18} strokeW={2} color={c.gradTop} /></View>}
      </View>
    </View>
  )
}

function SettingsPill({ onClick, disabled }: { onClick: () => void; disabled?: boolean }) {
  const p = usePress(disabled)
  return (
    <Glass dir="row" align="center" gap={11} h={40} pad={[0, 18, 0, 22]} radius={20} hover={p.hover} down={p.down}
           focusable={!disabled} disabled={disabled} onClick={onClick} opacity={disabled ? 0.45 : 1} {...p.bind}>
      <Icon name="engranaje" size={20} strokeW={2} />
      <Text size={13.5} weight={500} color={c.text} nowrap>Configuración rápida</Text>
      <Icon name="chevron" size={15} color={c.dim} />
    </Glass>
  )
}
