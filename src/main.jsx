import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import '@/styles/fonts.js'
import '@/styles/index.css'
import App from '@/App.jsx'
import { iniciarPWA } from '@/pwa/pwa.js'

iniciarPWA()

createRoot(document.getElementById('root')).render(
  <StrictMode>
    <App />
  </StrictMode>,
)
