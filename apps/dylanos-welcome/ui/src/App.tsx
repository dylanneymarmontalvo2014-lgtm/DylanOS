import type { ComponentType } from 'react'
import { View } from './host/primitives'
import type { KeyEvent } from './host/primitives'
import WindowFrame from './components/WindowFrame'
import type { StepId } from './data/types'
import AppsPage from './pages/AppsPage'
import ClosedScreen from './pages/ClosedScreen'
import FinishPage from './pages/FinishPage'
import PackagesPage from './pages/PackagesPage'
import ShortcutsPage from './pages/ShortcutsPage'
import TourPage from './pages/TourPage'
import WelcomePage from './pages/WelcomePage'
import { useWelcome } from './state/WelcomeContext'

const pages: Record<StepId, ComponentType> = {
  welcome: WelcomePage,
  tour: TourPage,
  apps: AppsPage,
  shortcuts: ShortcutsPage,
  packages: PackagesPage,
  finish: FinishPage,
}

export default function App() {
  const { stepId, direction, closed } = useWelcome()
  const Page = pages[stepId]
  return (
    <View
      flex={1}
      onKey={(ev: KeyEvent) => {
        const handler = (globalThis as any).__practiceKey as ((e: KeyEvent) => boolean) | undefined
        return handler ? handler(ev) : false
      }}
    >
      {closed ? (
        <ClosedScreen />
      ) : (
        <WindowFrame>
          <View key={stepId} flex={1} minH={0} anim={{ opacity: [0, 1], tx: [direction * 24, 0], dur: 250 }}>
            <Page />
          </View>
        </WindowFrame>
      )}
    </View>
  )
}
