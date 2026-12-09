import { useCallback, useState } from 'react'
import { Link, Outlet, useNavigate } from 'react-router-dom'
import Logo from '@/components/layout/Logo.jsx'
import MobileNavbar from '@/components/panel/MobileNavbar.jsx'
import Sidebar from '@/components/panel/Sidebar.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { useToast } from '@/hooks/useToast.js'
import { PATHS } from '@/routes/paths.js'
import './PanelLayout.css'

/** Estructura del área privada: menú lateral (cajón en móvil), barra inferior móvil y contenido. */
export default function PanelLayout() {
  const { profile, role, signOut } = useAuth()
  const { avisar } = useToast()
  const navigate = useNavigate()
  const [abierto, setAbierto] = useState(false)
  const [saliendo, setSaliendo] = useState(false)

  const cerrarMenu = useCallback(() => setAbierto(false), [])

  const salir = async () => {
    setSaliendo(true)
    await signOut()
    avisar('Cerraste sesión.', 'info')
    navigate(PATHS.login, { replace: true })
  }

  return (
    <div className="panel">
      <header className="panel__barra-movil">
        <Logo tamano={40} />
        <span className="panel__barra-titulo">Panel ANNYS</span>
        <Link to={PATHS.perfil} className="panel__barra-avatar" aria-label="Mi perfil">
          {(profile?.full_name ?? '?').trim().charAt(0).toUpperCase()}
        </Link>
      </header>

      <Sidebar
        profile={profile}
        role={role}
        abierto={abierto}
        onCerrar={cerrarMenu}
        onSalir={salir}
        saliendo={saliendo}
      />

      {abierto && <div className="panel__velo" onClick={cerrarMenu} aria-hidden="true" />}

      <main className="panel__contenido" id="contenido">
        <Outlet />
      </main>

      <MobileNavbar role={role} menuAbierto={abierto} onAbrirMenu={() => setAbierto(true)} />
    </div>
  )
}
