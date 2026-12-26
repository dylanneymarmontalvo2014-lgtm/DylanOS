import { Img, Text, View } from '../host/primitives'
import { assetPath } from '../host/native'
import { Button } from '../components/controls'
import { steps } from '../data/steps'
import { useWelcome } from '../state/WelcomeContext'
import { useTheme } from '../theme/theme'

export default function WelcomePage() {
  const t = useTheme()
  const { next, data } = useWelcome()
  const os = data.system?.osName
  const facts = [os ?? 'Debian 13 «trixie»', 'KDE Plasma 6', 'Crimson Glass']
  return (
    <View flex={1} minH={0} overflow="scroll" justify="center" align="center" pad={[24, 32]}>
      <View maxW={560} align="center" gap={0}>
        <View w={168} h={168} align="center" justify="center" m={[0, 0, 24, 0]}>
          <View abs left={22} top={22} right={22} bottom={22} radius={62} borderW={1} borderColor="rgba(220,20,60,0.35)"
                anim={{ scale: [1, 1.06], opacity: [1, 0.45], loop: true, dur: 1800, ease: 'inout' }} />
          <View abs left={0} top={0} right={0} bottom={0} radius={84} borderW={1} borderColor="rgba(220,20,60,0.16)"
                anim={{ scale: [1, 1.05], opacity: [0.9, 0.3], loop: true, dur: 1800, delay: 600, ease: 'inout' }} />
          <Img src={assetPath('logo.png')} w={96} h={96} fit="contain" anim={{ opacity: [0, 1], scale: [0.85, 1], dur: 600 }} />
        </View>
        <View anim={{ opacity: [0, 1], ty: [10, 0], dur: 500, delay: 120 }} align="center">
          <Text size={42} weight={720} spacing={-1} color={t.text} textAlign="center" nowrap>Welcome to DylanOS</Text>
        </View>
        <View m={[10, 0, 0, 0]} anim={{ opacity: [0, 1], ty: [10, 0], dur: 500, delay: 200 }}>
          <Text size={17} weight={560} color={t.accentText} textAlign="center">Nos alegra tenerte aquí.</Text>
        </View>
        <View m={[14, 0, 0, 0]} anim={{ opacity: [0, 1], ty: [10, 0], dur: 500, delay: 260 }}>
          <Text size={14.5} lh={1.6} color={t.dim} textAlign="center">
            DylanOS Crimson es un sistema ligero y elegante sobre Debian, con un escritorio propio, aplicaciones nativas y una sola herramienta para cada tarea. En unos minutos te enseñamos dónde está todo y dejas el sistema a tu medida.
          </Text>
        </View>
        <View dir="row" wrap gap={8} justify="center" m={[22, 0, 28, 0]} anim={{ opacity: [0, 1], ty: [10, 0], dur: 500, delay: 320 }}>
          {facts.map((f) => (
            <View key={f} h={26} pad={[0, 12]} radius={13} bg={t.surface} borderW={1} borderColor={t.border} align="center" justify="center">
              <Text size={12} color={t.dim} nowrap>{f}</Text>
            </View>
          ))}
        </View>
        <View anim={{ opacity: [0, 1], ty: [10, 0], dur: 500, delay: 380 }}>
          <Button iconEnd="arrowRight" onClick={next} big>Comenzar</Button>
        </View>
        <View m={[16, 0, 0, 0]}>
          <Text size={12} color={t.muted} textAlign="center">
            {`${steps.length} pasos · unos 3 minutos · puedes volver atrás en cualquier momento`}
          </Text>
        </View>
      </View>
    </View>
  )
}
