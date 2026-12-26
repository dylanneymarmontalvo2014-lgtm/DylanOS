import { useEffect, useState } from 'react'
import { Img, Text, View } from '../host/primitives'
import { assetPath, windowCommand } from '../host/native'
import { Button } from '../components/controls'
import { useWelcome } from '../state/WelcomeContext'
import { brand, radius, useTheme } from '../theme/theme'

export const AUTO_CLOSE_SECONDS = 5

// Tras «Explorar DylanOS»: si en 5 s no se pulsa «Abrir de nuevo», la ventana se cierra sola.
export default function ClosedScreen() {
  const t = useTheme()
  const { reopen } = useWelcome()
  const [left, setLeft] = useState(AUTO_CLOSE_SECONDS)

  useEffect(() => {
    if (left <= 0) {
      windowCommand('close')
      return
    }
    const id = setTimeout(() => setLeft((l) => l - 1), 1000)
    return () => clearTimeout(id)
  }, [left])

  return (
    <View
      flex={1} radius={radius.window} bg={t.winTop} bg2={t.winBottom} borderW={1} borderColor={t.borderStrong}
      align="center" justify="center" gap={0} specular specularColor={t.specular} dragWindow
      anim={{ opacity: [0, 1], dur: 300 }}
    >
      <Img src={assetPath('logo.png')} w={56} h={56} fit="contain" m={[0, 0, 16, 0]} />
      <Text size={20} weight={650} color={t.text}>Welcome to DylanOS</Text>
      <View m={[6, 0, 0, 0]}>
        <Text size={14} color={t.dim} textAlign="center">
          {`Esta ventana se cerrará en ${left} ${left === 1 ? 'segundo' : 'segundos'}.`}
        </Text>
      </View>
      <View w={240} h={4} radius={2} bg={t.track} overflow="hidden" m={[16, 0, 22, 0]}>
        <View h={4} w={(240 * left) / AUTO_CLOSE_SECONDS} bg={brand.crimson} transition={1000} />
      </View>
      <Button variant="ghost" icon="sparkles" onClick={reopen}>Abrir de nuevo DylanOS Welcome</Button>
    </View>
  )
}
