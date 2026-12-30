// Ventana del Centro de Control: panel de vidrio Crimson con hojas de detalle.
import { View } from './host/primitives'
import { MainPanel } from './panels/MainPanel'
import { AudioSheet, BluetoothSheet, FocusSheet, Notice, WifiSheet } from './panels/Sheets'
import { useStore } from './state/store'
import { c } from './theme'

export const PANEL_W = 440
export const MARGIN = 18

export default function App() {
  const { sheet, notice, loaded } = useStore()
  return (
    <View pad={MARGIN} align="start">
      <View
        w={PANEL_W} radius={26} pad={[18, 16, 16, 16]} overflow="hidden"
        bg={c.panelTop} bg2={c.panelBottom} grad="v" borderW={1.2} borderColor={c.edge}
        specular specularColor="rgba(255,255,255,0.3)" specularMid={c.shadowRed}
        shadowBlur={16} shadowY={6} shadowColor="rgba(0,0,0,0.5)"
        anim={{ dur: 280, ease: 'out', opacity: [0, 1], scale: [0.96, 1] }}
        opacity={loaded ? 1 : 0.92}
      >
        <View abs right={-150} bottom={-150} w={380} h={380} pointer="none"
              bg={c.glow} bg2={c.glowFade} grad="radial" glowY={0.5} glowR={0.5} />
        <View opacity={sheet ? 0 : 1} transition={180}>
          <MainPanel />
        </View>
        {sheet === 'wifi' && <WifiSheet />}
        {sheet === 'bluetooth' && <BluetoothSheet />}
        {sheet === 'focus' && <FocusSheet />}
        {sheet === 'audio' && <AudioSheet />}
        {notice && <Notice text={notice} />}
      </View>
    </View>
  )
}
