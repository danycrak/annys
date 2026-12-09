import { Link } from 'react-router-dom'
import { PackageSearch, Receipt } from 'lucide-react'
import Badge from '@/components/ui/Badge.jsx'
import { EmptyState, ErrorState, Skeleton } from '@/components/ui/States.jsx'
import { rutaVenta } from '@/routes/paths.js'
import { ESTADOS_VENTA, TIPOS_MOVIMIENTO } from '@/services/panelService.js'
import { formatearFechaHora } from '@/utils/fechas.js'
import { formatearPrecio } from '@/utils/format.js'
import './PanelBloques.css'

/** Actividad reciente: ventas y movimientos de inventario. */
export default function ActivityList({ eventos, error, onReintentar, mostrarVendedor = false }) {
  if (error) return <ErrorState compacto onReintentar={onReintentar} />
  if (eventos === undefined) {
    return (
      <div className="bloque-lista" aria-hidden="true">
        {[1, 2, 3].map((i) => (
          <Skeleton key={i} alto="44px" />
        ))}
      </div>
    )
  }
  if (eventos.length === 0) {
    return (
      <EmptyState compacto titulo="Todavía no hay actividad">
        Aquí aparecerán las ventas y los movimientos de inventario cuando se registren.
      </EmptyState>
    )
  }

  return (
    <ul className="bloque-lista lista-limpia">
      {eventos.map((e) => {
        const Icono = e.tipo === 'venta' ? Receipt : PackageSearch
        const estado = e.tipo === 'venta' ? ESTADOS_VENTA[e.estado] : TIPOS_MOVIMIENTO[e.movimiento]
        return (
          <li key={e.id} className="bloque-lista__fila">
            <span className="bloque-lista__icono" aria-hidden="true">
              <Icono size={18} />
            </span>
            <div className="bloque-lista__texto">
              <strong>{e.ventaId ? <Link to={rutaVenta(e.ventaId)}>{e.texto}</Link> : e.texto}</strong>
              <span className="texto-tenue">
                {formatearFechaHora(e.fecha)}
                {mostrarVendedor && e.vendedor ? ` · ${e.vendedor}` : ''}
              </span>
            </div>
            <div className="bloque-lista__dato">
              {e.tipo === 'venta' ? (
                <span className="cifra">{formatearPrecio(e.monto)}</span>
              ) : (
                <span className="cifra">{e.cantidad} u.</span>
              )}
              {estado && e.estado !== 'completed' && <Badge tono={estado.tono}>{estado.texto}</Badge>}
            </div>
          </li>
        )
      })}
    </ul>
  )
}
