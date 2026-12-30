// Piezas del lenguaje Crimson Glass: tarjetas, círculos, pastillas y deslizadores.
import { useEffect, useRef, useState, type ReactNode } from 'react'
import { Glyph, Text, View, type ViewProps } from '../host/primitives'
import { c, usePress } from '../theme'
import { solid, stroke, type SolidIcon, type StrokeIcon } from './icons'

export function Icon({ name, size = 20, color = c.text, strokeW = 1.9 }: { name: StrokeIcon; size?: number; color?: string; strokeW?: number }) {
  return <Glyph d={stroke[name]} size={size} color={color} strokeW={strokeW} />
}

export function Solid({ name, size = 20, color = c.text }: { name: SolidIcon; size?: number; color?: string }) {
  return <Glyph d={solid[name]} size={size} fill={color} strokeW={0} />
}

/**
 * Superficie de vidrio: degradado tenue, borde fino y línea especular.
 * `kind="button"` (botones circulares) usa una capa base casi transparente,
 * para que el blur del compositor se note detrás en vez de leerse como un
 * disco sólido; `kind="card"` (pastillas y tarjetas grandes) conserva algo
 * más de opacidad por legibilidad del texto que contienen.
 */
export function Glass({ hover, active, down, kind = 'card', children, ...rest }: ViewProps & {
  hover?: boolean; active?: boolean; down?: boolean; kind?: 'card' | 'button'
}) {
  const base = kind === 'button'
    ? { fill: c.buttonFill, fillBottom: c.buttonFillBottom, hover: c.buttonHover, hoverBottom: c.buttonHoverBottom, shadow: c.buttonShadow, blur: 7, y: 3 }
    : { fill: c.card, fillBottom: c.cardBottom, hover: c.cardHover, hoverBottom: c.cardHoverBottom, shadow: 'rgba(0,0,0,0.3)', blur: 10, y: 4 }
  const top = active ? (down ? c.gradDownTop : hover ? c.gradHoverTop : c.gradTop) : hover ? base.hover : base.fill
  const bottom = active ? (down ? c.gradDownBottom : hover ? c.gradHoverBottom : c.gradBottom) : hover ? base.hoverBottom : base.fillBottom
  return (
    <View
      bg={top} bg2={bottom} grad="v" borderW={1} borderColor={active ? c.edgeSoft : c.cardBorder}
      specular specularColor={active ? 'rgba(255,255,255,0.45)' : 'rgba(255,255,255,0.16)'} specularMid={c.shadowRed}
      shadowBlur={active ? 18 : base.blur} shadowY={active ? 6 : base.y} shadowColor={active ? c.shadowRed : base.shadow}
      scale={down ? 0.95 : 1} transition={160}
      {...rest}
    >
      {children}
    </View>
  )
}

export function Round({ size, active, onClick, disabled, label, children }: {
  size: number; active?: boolean; onClick?: () => void; disabled?: boolean; label?: string; children: ReactNode
}) {
  const p = usePress(disabled)
  return (
    <View align="center" gap={6} opacity={disabled ? 0.38 : 1}>
      <Glass
        kind="button" w={size} h={size} radius={size / 2} align="center" justify="center" active={active} hover={p.hover} down={p.down}
        focusable={!disabled} disabled={disabled} onClick={onClick} {...p.bind}
      >
        {children}
      </Glass>
      {label != null && <Text size={10.5} weight={500} color={c.dim} nowrap ellipsis lines={1} maxW={size + 10} textAlign="center">{label}</Text>}
    </View>
  )
}

/** Deslizador: el valor sale de la posición del puntero (0..1) que da onDrag. */
export function Slider({ value, onChange, onCommit, disabled }: {
  value: number; onChange: (v: number) => void; onCommit?: (v: number) => void; disabled?: boolean
}) {
  const [local, setLocal] = useState<number | null>(null)
  const last = useRef(value)
  const knob = 24
  const shown = Math.max(0, Math.min(100, local ?? value))
  useEffect(() => { if (local == null) last.current = value }, [value, local])
  return (
    <View
      flex={1} h={30} justify="center" opacity={disabled ? 0.38 : 1} disabled={disabled}
      onDrag={disabled ? undefined : (ev) => {
        // La perilla recorre el ancho menos su diámetro: se centra bajo el puntero.
        const span = Math.max(1, ev.w - knob)
        const v = Math.round(Math.max(0, Math.min(1, (ev.x * ev.w - knob / 2) / span)) * 100)
        last.current = v
        setLocal(v)
        onChange(v)
      }}
      onDragEnd={() => {
        if (onCommit) onCommit(last.current)
        setTimeout(() => setLocal(null), 600)
      }}
    >
      <View abs left={0} right={0} top={12.5} h={5} radius={2.5} bg={c.track} borderW={1} borderColor="rgba(0,0,0,0.25)" pointer="none" />
      <View abs left={knob / 2} right={knob / 2} top={12.5} h={5} dir="row" pointer="none">
        <View flex={shown} h={5} radius={2.5} bg={c.fillStart} bg2={c.fill} grad="h" shadowBlur={5} shadowColor={c.shadowRed} />
        <View flex={100 - shown} h={5} />
      </View>
      <View abs left={0} right={0} top={3} h={knob} dir="row" pointer="none">
        <View flex={shown} />
        <View w={knob} h={knob} radius={knob / 2} bg="#ffffff" bg2="#e6e6e6" grad="v" shadowBlur={8} shadowY={2} shadowColor="rgba(0,0,0,0.5)" />
        <View flex={100 - shown} />
      </View>
    </View>
  )
}

export function Switch({ on, onToggle, disabled }: { on: boolean; onToggle: () => void; disabled?: boolean }) {
  const p = usePress(disabled)
  return (
    <View
      w={44} h={26} radius={13} bg={on ? c.gradTop : 'rgba(255,255,255,0.16)'} bg2={on ? c.gradBottom : 'rgba(255,255,255,0.12)'}
      grad="v" transition={180} opacity={disabled ? 0.38 : p.hover ? 0.9 : 1} focusable={!disabled} disabled={disabled} onClick={onToggle} {...p.bind}
    >
      <View abs top={3} left={3} w={20} h={20} radius={10} bg="#ffffff" tx={on ? 18 : 0} transition={200}
            shadowBlur={4} shadowY={1} shadowColor="rgba(0,0,0,0.4)" />
    </View>
  )
}

export function Row({ selected, onClick, icon, iconSolid, title, detail, trailing, disabled }: {
  selected?: boolean; onClick?: () => void; icon?: StrokeIcon; iconSolid?: SolidIcon; title: string; detail?: string; trailing?: ReactNode; disabled?: boolean
}) {
  const p = usePress(disabled)
  return (
    <View
      dir="row" align="center" gap={12} pad={[9, 12]} radius={14}
      bg={selected ? c.selected : p.hover ? c.rowHover : c.row} borderW={1} borderColor={selected ? c.selectedBorder : 'rgba(255,255,255,0.06)'}
      transition={140} focusable={!disabled} disabled={disabled} onClick={onClick} opacity={disabled ? 0.5 : 1} {...p.bind}
    >
      <View w={32} h={32} radius={16} align="center" justify="center"
            bg={selected ? c.gradTop : 'rgba(255,255,255,0.08)'} bg2={selected ? c.gradBottom : 'rgba(255,255,255,0.08)'} grad="v">
        {icon && <Icon name={icon} size={17} />}
        {iconSolid && <Solid name={iconSolid} size={17} />}
      </View>
      <View flex={1} gap={1} align="stretch">
        <Text size={13} weight={600} color={c.text} nowrap ellipsis lines={1}>{title}</Text>
        {detail && <Text size={11} color={c.dim} nowrap ellipsis lines={1}>{detail}</Text>}
      </View>
      {trailing}
    </View>
  )
}

export function SmallButton({ label, onClick, disabled }: { label: string; onClick: () => void; disabled?: boolean }) {
  const p = usePress(disabled)
  return (
    <Glass h={34} pad={[0, 16]} radius={17} align="center" justify="center" hover={p.hover} down={p.down}
           focusable={!disabled} disabled={disabled} onClick={onClick} opacity={disabled ? 0.4 : 1} {...p.bind}>
      <Text size={12} weight={600} color={c.text} nowrap>{label}</Text>
    </Glass>
  )
}
