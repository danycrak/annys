import { NavLink, useLocation } from 'react-router-dom'
import { PATHS } from '@/routes/paths.js'
import './Informes.css'

/** Pestañas de la sección de informes. Conserva los filtros (periodo, vendedor) al cambiar. */
export default function ReportsNav({ esAdmin }) {
  const { search } = useLocation()
  const pestanas = [
    { to: PATHS.informes, texto: 'Resumen', end: true },
    { to: PATHS.informesProductos, texto: 'Productos' },
    ...(esAdmin ? [{ to: PATHS.informesVendedores, texto: 'Vendedores' }] : []),
    { to: PATHS.cierres, texto: 'Cierres mensuales' },
  ]
  return (
    <nav className="pestanas-informe no-imprimir" aria-label="Secciones de informes">
      {pestanas.map((p) => (
        <NavLink
          key={p.to}
          to={p.to === PATHS.cierres ? p.to : `${p.to}${search}`}
          end={p.end}
          className={({ isActive }) => `pestanas-informe__enlace ${isActive ? 'is-activa' : ''}`}
        >
          {p.texto}
        </NavLink>
      ))}
    </nav>
  )
}
