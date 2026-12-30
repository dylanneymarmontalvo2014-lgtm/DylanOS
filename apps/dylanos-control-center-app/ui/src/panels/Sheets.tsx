// Hojas de detalle que se deslizan sobre el panel: Wi-Fi, Bluetooth, No molestar y audio.
import type { ReactNode } from 'react'
import { Text, View } from '../host/primitives'
import { Icon, Round, Row, SmallButton, Slider, Solid, Switch } from '../components/ui'
import type { StrokeIcon } from '../components/icons'
import { c } from '../theme'
import { useStore } from '../state/store'
import type { LauncherId } from '../state/types'

function Sheet({ title, action, children, footer }: { title: string; action?: ReactNode; children: ReactNode; footer?: ReactNode }) {
  const { openSheet } = useStore()
  return (
    <View
      abs left={0} right={0} top={0} bottom={0} radius={26} pad={[16, 16, 14, 16]} gap={10}
      bg={c.sheetTop} bg2={c.sheetBottom} grad="v" borderW={1} borderColor={c.edge} specular specularMid={c.shadowRed}
      anim={{ dur: 260, ease: 'out', opacity: [0, 1], tx: [24, 0] }}
    >
      <View dir="row" align="center" gap={12} pad={[0, 0, 4, 0]}>
        <Round size={38} onClick={() => openSheet(null)}><Icon name="atras" size={18} strokeW={2.2} /></Round>
        <Text flex={1} size={17} weight={700} color={c.text} nowrap ellipsis lines={1}>{title}</Text>
        {action}
      </View>
      <View flex={1} overflow="scroll" gap={7}>{children}</View>
      {footer && <View dir="row" justify="end">{footer}</View>}
    </View>
  )
}

function Section({ children }: { children: string }) {
  return <Text size={10.5} weight={650} upper spacing={1.1} color={c.muted} m={[6, 4, 0, 4]}>{children}</Text>
}

function Empty({ children }: { children: string }) {
  return <Text size={12.5} color={c.dim} textAlign="center" m={[24, 10]}>{children}</Text>
}

function SettingsLink({ id, label }: { id: LauncherId; label: string }) {
  const { s, launch } = useStore()
  return <SmallButton label={label} disabled={!s.launchers[id]} onClick={() => launch(id)} />
}

function signalBars(signal: number) {
  return signal >= 75 ? 'Excelente' : signal >= 50 ? 'Buena' : signal >= 25 ? 'Débil' : 'Muy débil'
}

export function WifiSheet() {
  const { s, patch, act } = useStore()
  const w = s.wifi
  const on = !!w.enabled
  return (
    <Sheet
      title="Wi-Fi"
      action={<Switch on={on} disabled={!w.available} onToggle={() => {
        patch('wifi', { enabled: !on })
        act('wifi_power', on ? 'off' : 'on', 'wifi', 1500)
      }} />}
      footer={<SettingsLink id="red" label="Configuración de red…" />}
    >
      {!on ? <Empty>El Wi-Fi está desactivado.</Empty> : (
        <>
          <Section>Redes disponibles</Section>
          {(w.networks ?? []).length === 0 && <Empty>No se encontraron redes.</Empty>}
          {(w.networks ?? []).map((n) => (
            <Row
              key={n.ssid} selected={n.active} icon="wifi" title={n.ssid}
              detail={`${n.active ? 'Conectada · ' : ''}${signalBars(n.signal)}${n.secure ? ' · Protegida' : ' · Abierta'}`}
              trailing={n.active ? <Icon name="check" size={18} strokeW={2.4} /> : n.secure ? <Icon name="candado" size={15} color={c.dim} /> : undefined}
              onClick={() => {
                if (n.active) return
                patch('wifi', { networks: (w.networks ?? []).map((x) => ({ ...x, active: x.ssid === n.ssid })), ssid: n.ssid })
                act('wifi_connect', n.ssid, 'wifi', 800)
              }}
            />
          ))}
        </>
      )}
    </Sheet>
  )
}

const btIcons: Record<string, StrokeIcon> = {
  auriculares: 'auriculares', teclado: 'teclado', raton: 'raton', mando: 'mando', telefono: 'telefono', dispositivo: 'dispositivo',
}

export function BluetoothSheet() {
  const { s, patch, act } = useStore()
  const bt = s.bluetooth
  const on = !!bt.powered
  return (
    <Sheet
      title="Bluetooth"
      action={<Switch on={on} disabled={!bt.available} onToggle={() => {
        patch('bluetooth', { powered: !on })
        act('bt_power', on ? 'off' : 'on', 'bluetooth', 1200)
      }} />}
      footer={<SettingsLink id="bluetooth" label="Configuración de Bluetooth…" />}
    >
      {!on ? <Empty>El Bluetooth está desactivado.</Empty> : (
        <>
          <Section>Dispositivos vinculados</Section>
          {(bt.devices ?? []).length === 0 && <Empty>No hay dispositivos vinculados.</Empty>}
          {(bt.devices ?? []).map((d) => (
            <Row
              key={d.mac} selected={d.connected} icon={btIcons[d.kind] ?? 'dispositivo'} title={d.name}
              detail={d.connected ? `Conectado${d.battery != null ? ` · ${d.battery} %` : ''}` : 'No conectado'}
              onClick={() => {
                patch('bluetooth', { devices: (bt.devices ?? []).map((x) => (x.mac === d.mac ? { ...x, connected: !x.connected } : x)) })
                act('bt_device', `${d.connected ? 'disconnect' : 'connect'}:${d.mac}`, 'bluetooth', 600)
              }}
            />
          ))}
        </>
      )}
    </Sheet>
  )
}

const focusModes = [
  { id: '1h', title: 'Durante 1 hora' },
  { id: '4h', title: 'Durante 4 horas' },
  { id: 'manana', title: 'Hasta mañana', detail: 'Se desactiva a las 8:00' },
]

export function FocusSheet() {
  const { s, patch, act } = useStore()
  const f = s.focus
  return (
    <Sheet
      title="No molestar"
      action={<Switch on={f.active} disabled={!f.available} onToggle={() => {
        patch('focus', { active: !f.active })
        act('focus_set', f.active ? 'off' : '1h', 'focus', 400)
      }} />}
      footer={<SettingsLink id="notificaciones" label="Notificaciones…" />}
    >
      <Text size={12} lh={1.45} color={c.dim} m={[0, 4, 4, 4]}>
        Silencia las notificaciones de Plasma. Las alarmas críticas siguen apareciendo.
      </Text>
      {f.active && f.until && <Row selected iconSolid="luna" title="Activado" detail={`Hasta las ${f.until}`} />}
      <Section>Activar</Section>
      {focusModes.map((m) => (
        <Row key={m.id} icon="reloj" title={m.title} detail={m.detail} disabled={!f.available}
             onClick={() => {
               patch('focus', { active: true })
               act('focus_set', m.id, 'focus', 400)
             }} />
      ))}
    </Sheet>
  )
}

const sinkIcons: Record<string, StrokeIcon> = { altavoz: 'monitor', auriculares: 'auriculares', monitor: 'monitor' }

export function AudioSheet() {
  const { s, patch, act, hold } = useStore()
  const a = s.audio
  return (
    <Sheet title="Salida de audio" footer={<SettingsLink id="sonido" label="Configuración de sonido…" />}>
      <Section>Dispositivo de salida</Section>
      {(a.sinks ?? []).map((k) => (
        <Row
          key={k.name} selected={k.name === a.sink} title={k.description}
          icon={k.kind === 'altavoz' ? undefined : sinkIcons[k.kind]} iconSolid={k.kind === 'altavoz' ? 'altavoz' : undefined}
          trailing={k.name === a.sink ? <Icon name="check" size={18} strokeW={2.4} /> : undefined}
          onClick={() => {
            patch('audio', { sink: k.name })
            act('sink', k.name, 'audio')
          }}
        />
      ))}
      <Section>Micrófono</Section>
      {a.mic == null ? <Empty>Micrófono no detectado.</Empty> : (
        <View dir="row" align="center" gap={12} pad={[6, 12]} radius={14} bg={c.row}>
          <Round size={34} active={!a.micMuted} onClick={() => {
            patch('audio', { micMuted: !a.micMuted })
            act('mic_mute', '', 'audio')
          }}><Icon name="microfono" size={17} /></Round>
          <Slider
            value={a.micMuted ? 0 : a.mic ?? 0}
            onChange={(v) => { hold(true); patch('audio', { mic: v }) }}
            onCommit={(v) => { hold(false); act('mic', String(v), 'audio', 300) }}
          />
          <Text size={12} color={c.dim} w={38} textAlign="right">{a.micMuted ? 'Off' : `${a.mic} %`}</Text>
        </View>
      )}
    </Sheet>
  )
}

export function Notice({ text }: { text: string }) {
  return (
    <View abs left={24} right={24} bottom={16} pad={[9, 14]} radius={14} bg="rgba(14,4,7,0.95)" borderW={1} borderColor={c.edge}
          dir="row" gap={8} align="center" anim={{ dur: 200, opacity: [0, 1], ty: [8, 0] }}>
      <Solid name="punto" size={10} color={c.gradTop} />
      <Text flex={1} size={11.5} color={c.text} lines={2} ellipsis>{text}</Text>
    </View>
  )
}
