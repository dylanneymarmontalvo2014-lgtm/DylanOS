import { render } from './host/reconciler'
import App from './App'
import { StoreProvider, useStore } from './state/store'
import { useEffect } from 'react'

// Escape cierra primero la hoja abierta; el contenedor Qt cierra la ventana si devuelve false.
function EscapeBridge() {
  const { sheet, openSheet } = useStore()
  useEffect(() => {
    ;(globalThis as any).__escape = () => {
      if (sheet) {
        openSheet(null)
        return true
      }
      return false
    }
  }, [sheet, openSheet])
  return null
}

render(
  <StoreProvider>
    <EscapeBridge />
    <App />
  </StoreProvider>,
)
