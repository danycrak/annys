import { BrowserRouter } from 'react-router-dom'
import { AuthProvider } from '@/context/AuthContext.jsx'
import { CategoriasProvider } from '@/context/CategoriasContext.jsx'
import { ToastProvider } from '@/context/ToastContext.jsx'
import ScrollToTop from '@/routes/ScrollToTop.jsx'
import AppRouter from '@/routes/AppRouter.jsx'
import AvisosPWA from '@/components/pwa/AvisosPWA.jsx'

export default function App() {
  return (
    <BrowserRouter>
      <ScrollToTop />
      <AuthProvider>
        <ToastProvider>
          <CategoriasProvider>
            <AppRouter />
            <AvisosPWA />
          </CategoriasProvider>
        </ToastProvider>
      </AuthProvider>
    </BrowserRouter>
  )
}
