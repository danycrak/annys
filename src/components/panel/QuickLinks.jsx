import { Link } from 'react-router-dom'
import { ChevronRight } from 'lucide-react'
import './PanelBloques.css'

/** Accesos rápidos a módulos. enlaces: [{ to, icono, titulo, detalle }] */
export default function QuickLinks({ enlaces }) {
  return (
    <ul className="accesos lista-limpia">
      {enlaces.map(({ to, icono: Icono, titulo, detalle }) => (
        <li key={to}>
          <Link to={to} className="accesos__enlace">
            <span className="accesos__icono" aria-hidden="true">
              <Icono size={20} />
            </span>
            <span className="accesos__texto">
              <strong>{titulo}</strong>
              {detalle && <small>{detalle}</small>}
            </span>
            <ChevronRight size={18} aria-hidden="true" className="accesos__flecha" />
          </Link>
        </li>
      ))}
    </ul>
  )
}
