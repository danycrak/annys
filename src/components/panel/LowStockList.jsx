import { Link } from 'react-router-dom'
import { CircleCheck, TriangleAlert } from 'lucide-react'
import Badge from '@/components/ui/Badge.jsx'
import { EmptyState } from '@/components/ui/States.jsx'
import { PATHS } from '@/routes/paths.js'
import './PanelBloques.css'

/** Productos activos con stock igual o menor al mínimo definido por su vendedor. */
export default function LowStockList({ productos, nombresVendedor, limite = 5 }) {
  if (!productos.length) {
    return (
      <EmptyState compacto icono={CircleCheck} titulo="Sin productos con stock bajo">
        Todos los productos activos están por encima de su stock mínimo.
      </EmptyState>
    )
  }
  return (
    <>
      <ul className="bloque-lista lista-limpia">
        {productos.slice(0, limite).map((p) => (
          <li key={p.id} className="bloque-lista__fila">
            <span className="bloque-lista__icono bloque-lista__icono--aviso" aria-hidden="true">
              <TriangleAlert size={18} />
            </span>
            <div className="bloque-lista__texto">
              <strong>{p.nombre}</strong>
              <span className="texto-tenue">
                Mínimo: {p.minimo}
                {nombresVendedor ? ` · ${nombresVendedor.get(p.vendedorId) ?? ''}` : ''}
              </span>
            </div>
            <div className="bloque-lista__dato">
              <Badge tono={p.stock === 0 ? 'error' : 'aviso'}>{p.stock === 0 ? 'Agotado' : `${p.stock} u.`}</Badge>
            </div>
          </li>
        ))}
      </ul>
      {productos.length > limite && (
        <Link className="bloque__ver-todo" to={`${PATHS.productos}?estado=stock-bajo`}>
          Ver los {productos.length} productos con stock bajo
        </Link>
      )}
    </>
  )
}
