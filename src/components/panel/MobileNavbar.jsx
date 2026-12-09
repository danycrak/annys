import { NavLink } from 'react-router-dom'
import { Menu } from 'lucide-react'
import { enlacesMovil } from './navegacion.js'

/** Barra inferior para celulares: 4 accesos directos y el botón del menú completo. */
export default function MobileNavbar({ role, menuAbierto, onAbrirMenu }) {
  return (
    <nav className="panel-nav-movil" aria-label="Accesos rápidos">
      {enlacesMovil(role).map(({ to, texto, corto, icono: Icono }) => (
        <NavLink key={to} to={to} end className="panel-nav-movil__enlace">
          <Icono size={22} aria-hidden="true" />
          <span>{corto ?? texto}</span>
        </NavLink>
      ))}
      <button
        type="button"
        className="panel-nav-movil__enlace"
        aria-expanded={menuAbierto}
        aria-controls="panel-menu"
        onClick={onAbrirMenu}
      >
        <Menu size={22} aria-hidden="true" />
        <span>Menú</span>
      </button>
    </nav>
  )
}
