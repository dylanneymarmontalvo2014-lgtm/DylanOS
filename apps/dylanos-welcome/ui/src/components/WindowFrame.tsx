import type { ReactNode } from 'react'
import { Img, Text, View } from '../host/primitives'
import { assetPath, windowCommand } from '../host/native'
import { steps } from '../data/steps'
import { useWelcome } from '../state/WelcomeContext'
import { brand, radius, usePress, useTheme } from '../theme/theme'
import { Icon } from './controls'

function Traffic({ color, onClick }: { color: string; onClick: () => void }) {
  const p = usePress()
  return <View w={14} h={14} radius={7} bg={color} opacity={p.down ? 0.7 : 1} focusable onClick={onClick} {...p.bind} />
}

// Ventana DylanOS sin marco: semáforos a la izquierda (mismos colores y tamaño
// que WindowControls.qml de Configuration y Explorer) y fondo de vidrio.
export default function WindowFrame({ children }: { children: ReactNode }) {
  const t = useTheme()
  return (
    <View
      flex={1} dir="row" radius={radius.window} bg={t.winTop} bg2={t.winBottom} borderW={1} borderColor={t.borderStrong}
      overflow="hidden" specular specularColor={t.specular} anim={{ opacity: [0, 1], ty: [14, 0], dur: 380 }}
    >
      <Sidebar />
      <View flex={1} minW={0}>{children}</View>
      <View abs top={0} left={280} right={0} h={26} dragWindow />
    </View>
  )
}

function Sidebar() {
  const t = useTheme()
  const { index, visited, goTo } = useWelcome()
  const pct = index / (steps.length - 1)
  return (
    <View w={280} bg={t.sidebar} pad={[18, 16, 20, 16]} gap={4} borderW={0} dragWindow>
      <View dir="row" gap={6} pad={[2, 4, 16, 4]} dragWindow>
        <Traffic color="#ff5f57" onClick={() => windowCommand('close')} />
        <Traffic color="#febc2e" onClick={() => windowCommand('minimize')} />
        <Traffic color="#28c840" onClick={() => windowCommand('maximize')} />
      </View>
      <View dir="row" align="center" gap={12} pad={[0, 6, 20, 6]} dragWindow>
        <Img src={assetPath('logo.png')} w={30} h={30} fit="contain" />
        <View gap={0}>
          <Text size={15} weight={650} color={t.text}>DylanOS</Text>
          <Text size={11} spacing={0.5} upper color={t.dim}>Welcome</Text>
        </View>
      </View>

      {steps.map((s, i) => (
        <StepRow key={s.id} i={i} current={i === index} done={i < index} reachable={i <= visited + 1} onClick={() => goTo(s.id)} />
      ))}

      <View grow={1} />
      <View gap={8} pad={[16, 6, 0, 6]}>
        <View dir="row" justify="between">
          <Text size={11} color={t.dim}>Progreso</Text>
          <Text size={11} color={t.dim}>{`${index + 1} de ${steps.length}`}</Text>
        </View>
        <View h={6} radius={3} bg={t.track} overflow="hidden">
          <View h={6} w={Math.max(6, pct * 226)} radius={3} bg={brand.gradBottom} bg2={brand.gradHoverTop} grad="h" transition={420} />
        </View>
      </View>
    </View>
  )
}

function StepRow({ i, current, done, reachable, onClick }: { i: number; current: boolean; done: boolean; reachable: boolean; onClick: () => void }) {
  const t = useTheme()
  const p = usePress(!reachable)
  const s = steps[i]
  return (
    <View
      dir="row" align="center" gap={12} pad={[9, 10]} radius={10} borderW={current ? 1 : 0} borderColor="rgba(220,20,60,0.55)"
      bg={current ? 'rgba(220,20,60,0.2)' : p.hover ? t.surfaceHover : 'rgba(0,0,0,0)'} transition={140}
      opacity={reachable ? 1 : 0.45} focusable disabled={!reachable} onClick={onClick} {...p.bind}
    >
      <View
        w={30} h={30} radius={9} align="center" justify="center"
        bg={current ? brand.gradTop : done ? t.accentSoft : t.surfaceStrong} bg2={current ? brand.gradBottom : undefined}
        shadowBlur={current ? 10 : 0} shadowY={4} shadowColor="rgba(220,20,60,0.4)" transition={200}
      >
        <Icon name={done ? 'check' : s.icon} size={done ? 15 : 16} color={current ? '#fff' : done ? t.accentText : t.dim} strokeW={done ? 2.4 : 1.8} />
      </View>
      <View flex={1} minW={0}>
        <Text size={13.5} weight={560} color={t.text} lines={1} ellipsis>{s.title}</Text>
        <Text size={11} color={t.dim} lines={1} ellipsis>{s.subtitle}</Text>
      </View>
    </View>
  )
}
