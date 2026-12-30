import type { ReactNode } from 'react'
import { View } from '../host/primitives'
import { steps } from '../data/steps'
import { useWelcome } from '../state/WelcomeContext'
import { accentA, brand, useTheme } from '../theme/theme'
import { Button } from './controls'

function Dot({ current, done, onClick }: { current: boolean; done: boolean; onClick: () => void }) {
  const t = useTheme()
  return (
    <View
      w={current ? 22 : 6} h={6} radius={3} bg={current ? brand.crimson : done ? accentA(0.55) : t.track}
      transition={250} onClick={onClick}
    />
  )
}

export function StepFooter({ nextLabel = 'Continuar', hideNext, extra }: { nextLabel?: string; hideNext?: boolean; extra?: ReactNode }) {
  const t = useTheme()
  const { index, back, next, goTo, visited } = useWelcome()
  return (
    <View dir="row" align="center" gap={16} pad={[14, 24]} borderW={0}>
      <View abs top={0} left={0} right={0} h={1} bg={t.border} />
      <View flex={1} dir="row" justify="start">
        {index > 0 && <Button variant="ghost" icon="arrowLeft" onClick={back}>Atrás</Button>}
      </View>
      <View dir="row" gap={6} align="center">
        {steps.map((s, i) => (
          <Dot key={s.id} current={i === index} done={i < index} onClick={() => i <= visited + 1 && goTo(s.id)} />
        ))}
      </View>
      <View flex={1} dir="row" justify="end" align="center" gap={12}>
        {extra}
        {!hideNext && <Button iconEnd="arrowRight" onClick={next}>{nextLabel}</Button>}
      </View>
    </View>
  )
}

/** Contenido desplazable + pie común. */
export function Page({ children, footer }: { children: ReactNode; footer: ReactNode }) {
  return (
    <View flex={1} minH={0}>
      <View flex={1} minH={0} overflow="scroll" pad={[36, 40, 24, 40]}>{children}</View>
      {footer}
    </View>
  )
}

