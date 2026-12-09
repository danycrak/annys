import { useEffect, useRef } from 'react'
import { NavLink } from 'react-router-dom'
import { LogOut, X } from 'lucide-react'
import Logo from '@/components/layout/Logo.jsx'
import BotonInstalar from '@/components/pwa/BotonInstalar.jsx'
import { gruposPanel } from './navegacion.js'

const NOMBRE_ROL = { admin: 'Administrador', seller: 'Vendedor' }

/**
 * Menú lateral del panel. En escritorio está fijo; en celulares es un cajón
 * que se abre desde la barra inferior (Esc o el velo lo cierran).
 */
export default function Sidebar({ profile, role, abierto, onCerrar, onSalir, saliendo }) {
  const ref = useRef(null)

  useEffect(() => {
    if (!abierto) return
    ref.current?.querySelector('a, button')?.focus()
    const alPulsar = (e) => e.key === 'Escape' && onCerrar()
    window.addEventListener('keydown', alPulsar)
    return () => window.removeEventListener('keydown', alPulsar)
  }, [abierto, onCerrar])

  return (
    <aside
      id="panel-menu"
      ref={ref}
      className={`panel__lateral ${abierto ? 'is-abierto' : ''}`}
      aria-label="Menú del panel"
    >
      <div className="panel__marca">
        <Logo tamano={56} />
        <span>Tu bazar online</span>
        <button type="button" className="panel__cerrar-cajon" onClick={onCerrar} aria-label="Cerrar menú">
          <X size={22} aria-hidden="true" />
        </button>
      </div>

      <div className="panel__usuario">
        <span className="panel__avatar" aria-hidden="true">
          {(profile?.full_name ?? '?').trim().charAt(0).toUpperCase()}
        </span>
        <div className="panel__usuario-datos">
          <strong>{profile?.full_name}</strong>
          <span className={`panel__rol panel__rol--${role}`}>{NOMBRE_ROL[role] ?? role}</span>
        </div>
      </div>

      <nav className="panel__nav" aria-label="Panel">
        {gruposPanel(role).map((grupo) => (
          <div key={grupo.titulo} className="panel__grupo">
            <span className="panel__grupo-titulo">{grupo.titulo}</span>
            {grupo.enlaces.map(({ to, texto, icono: Icono, publica }) => (
              <NavLink key={to} to={to} end={!publica} className="panel__enlace" onClick={onCerrar}>
                <Icono size={18} aria-hidden="true" />
                <span>{texto}</span>
              </NavLink>
            ))}
          </div>
        ))}
      </nav>

      <BotonInstalar className="panel__instalar" />

      <button type="button" className="panel__salir" onClick={onSalir} disabled={saliendo}>
        <LogOut size={18} aria-hidden="true" />
        <span>{saliendo ? 'Cerrando sesión…' : 'Cerrar sesión'}</span>
      </button>
    </aside>
  )
}
