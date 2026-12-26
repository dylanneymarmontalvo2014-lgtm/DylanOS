import { render } from './host/reconciler'
import App from './App'
import { WelcomeProvider } from './state/WelcomeContext'

render(
  <WelcomeProvider>
    <App />
  </WelcomeProvider>,
)
