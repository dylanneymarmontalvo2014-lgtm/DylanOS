import type { ReactNode } from 'react'
import { Glyph, Text, View } from '../host/primitives'
import type { IconName } from '../data/types'
import { brand, usePress, useTheme } from '../theme/theme'
import { iconPaths } from './icons'

export function Icon({ name, size = 20, color, strokeW = 1.8 }: { name: IconName; size?: number; color?: string; strokeW?: number }) {
  const t = useTheme()
  return <Glyph d={iconPaths[name]} size={size} color={color ?? t.text} strokeW={strokeW} />
}

interface ButtonProps {
  children: ReactNode
  onClick?: () => void
  variant?: 'primary' | 'ghost' | 'quiet'
  icon?: IconName
  iconEnd?: IconName
  disabled?: boolean
  big?: boolean
}

export function Button({ children, onClick, variant = 'primary', icon, iconEnd, disabled, big }: ButtonProps) {
  const t = useTheme()
  const p = usePress(disabled)
  const primary = variant === 'primary'
  const fg = primary ? '#ffffff' : t.text
  let bg: string | undefined
  let bg2: string | undefined
  if (primary) {
    bg = p.down ? brand.gradPressedTop : p.hover ? brand.gradHoverTop : brand.gradTop
    bg2 = p.down ? brand.gradPressedBottom : p.hover ? brand.gradHoverBottom : brand.gradBottom
  } else if (variant === 'ghost') {
    bg = p.hover ? t.surfaceHover : t.surface
  } else {
    bg = p.hover ? t.surfaceHover : 'rgba(0,0,0,0)'
  }
  return (
    <View
      dir="row" align="center" justify="center" gap={8} h={big ? 46 : 40} pad={[0, big ? 28 : 18]} radius={10}
      bg={bg} bg2={bg2} borderW={variant === 'ghost' ? 1 : 0} borderColor={p.hover ? t.borderStrong : t.border}
      shadowBlur={primary ? 14 : 0} shadowY={5} shadowColor="rgba(220,20,60,0.35)"
      scale={p.down ? 0.97 : 1} opacity={disabled ? 0.4 : 1} transition={140}
      focusable disabled={disabled} onClick={onClick} {...p.bind}
    >
      {icon && <Icon name={icon} size={18} color={fg} />}
      <Text size={big ? 15 : 13.5} weight={600} color={fg} nowrap>{children}</Text>
      {iconEnd && <Icon name={iconEnd} size={18} color={fg} />}
    </View>
  )
}

export function Kbd({ keys, small }: { keys: string[]; small?: boolean }) {
  const t = useTheme()
  const h = small ? 22 : 26
  return (
    <View dir="row" align="center" gap={4}>
      {keys.map((k, i) => (
        <View key={k + i} dir="row" align="center" gap={4}>
          {i > 0 && <Text size={11} color={t.muted}>+</Text>}
          <View
            minW={small ? 22 : 28} h={h} pad={[0, small ? 6 : 8]} radius={7} bg={t.surfaceStrong} borderW={1}
            borderColor={t.borderStrong} align="center" justify="center"
          >
            <Text size={small ? 11 : 12} weight={600} mono color={t.text} nowrap>{k}</Text>
          </View>
        </View>
      ))}
    </View>
  )
}

export function Switch({ checked, onChange, label, description }: { checked: boolean; onChange: (v: boolean) => void; label: string; description?: string }) {
  const t = useTheme()
  const p = usePress()
  return (
    <View dir="row" align="center" gap={16} focusable onClick={() => onChange(!checked)} {...p.bind}>
      <View flex={1} gap={1}>
        <Text size={13.5} weight={560} color={t.text}>{label}</Text>
        {description && <Text size={12} color={t.dim}>{description}</Text>}
      </View>
      <View
        w={42} h={24} radius={12} bg={checked ? brand.gradTop : t.track} bg2={checked ? brand.gradBottom : t.track}
        transition={180} opacity={p.hover ? 0.92 : 1} self="center"
      >
        <View abs top={3} left={3} w={18} h={18} radius={9} bg="#ffffff" tx={checked ? 18 : 0} transition={180}
              shadowBlur={3} shadowY={1} shadowColor="rgba(0,0,0,0.4)" />
      </View>
    </View>
  )
}

export function Segmented<T extends string>({ value, onChange, options }: {
  value: T
  onChange: (v: T) => void
  options: { value: T; label: string; icon?: IconName }[]
}) {
  const t = useTheme()
  return (
    <View dir="row" gap={2} pad={3} radius={10} bg={t.field} borderW={1} borderColor={t.border} self="start">
      {options.map((o) => (
        <Seg key={o.value} active={o.value === value} onClick={() => onChange(o.value)} icon={o.icon} label={o.label} />
      ))}
    </View>
  )
}

function Seg({ active, onClick, icon, label }: { active: boolean; onClick: () => void; icon?: IconName; label: string }) {
  const t = useTheme()
  const p = usePress()
  return (
    <View
      dir="row" align="center" gap={6} h={30} pad={[0, 14]} radius={8}
      bg={active ? t.surfaceStrong : p.hover ? t.surface : 'rgba(0,0,0,0)'} borderW={active ? 1 : 0} borderColor={brand.crimson}
      transition={140} focusable onClick={onClick} {...p.bind}
    >
      {icon && <Icon name={icon} size={16} color={active ? t.text : t.dim} />}
      <Text size={13} weight={550} color={active ? t.text : t.dim}>{label}</Text>
    </View>
  )
}

export function Badge({ label, tone }: { label: string; tone: 'accent' | 'neutral' | 'dashed' }) {
  const t = useTheme()
  return (
    <View
      h={20} pad={[0, 8]} radius={10} align="center" justify="center"
      bg={tone === 'accent' ? t.accentSoft : tone === 'neutral' ? t.surfaceStrong : 'rgba(0,0,0,0)'}
      borderW={tone === 'dashed' ? 1 : tone === 'accent' ? 1 : 0}
      borderColor={tone === 'accent' ? 'rgba(220,20,60,0.3)' : t.borderStrong}
    >
      <Text size={10.5} weight={650} color={tone === 'accent' ? t.accentText : t.dim} nowrap>{label}</Text>
    </View>
  )
}

export function PageHeader({ eyebrow, title, lead }: { eyebrow: string; title: string; lead?: string }) {
  const t = useTheme()
  return (
    <View gap={6} maxW={680} pad={[0, 0, 24, 0]}>
      <Text size={11} weight={650} spacing={0.9} upper color={t.accentText}>{eyebrow}</Text>
      <Text size={26} weight={680} color={t.text}>{title}</Text>
      {lead && <Text size={14} lh={1.55} color={t.dim}>{lead}</Text>}
    </View>
  )
}
