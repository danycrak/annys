import { Outlet } from 'react-router-dom'
import Header from '@/components/layout/Header.jsx'
import Footer from '@/components/layout/Footer.jsx'
import './PublicLayout.css'

// Estructura de la parte pública (catálogo para clientes sin cuenta).
export default function PublicLayout() {
  return (
    <div className="layout-publico">
      <Header />
      <main className="layout-publico__contenido">
        <Outlet />
      </main>
      <Footer />
    </div>
  )
}
