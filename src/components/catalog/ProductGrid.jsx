import { PackageSearch } from 'lucide-react'
import { EmptyState, ErrorState, Skeleton } from '@/components/ui/States.jsx'
import ProductCard from './ProductCard.jsx'
import './ProductCard.css'

function TarjetaEsqueleto() {
  return (
    <div className="tarjeta-producto tarjeta-producto--esqueleto" aria-hidden="true">
      <Skeleton alto="auto" className="tarjeta-producto__imagen" />
      <div className="tarjeta-producto__cuerpo">
        <Skeleton alto="0.75rem" ancho="40%" />
        <Skeleton alto="1rem" ancho="85%" />
        <Skeleton alto="1.25rem" ancho="50%" />
        <Skeleton alto="36px" />
      </div>
    </div>
  )
}

/**
 * Rejilla de productos con sus tres estados: cargando (esqueletos), error y vacío.
 * productos === null significa "cargando".
 */
export default function ProductGrid({ productos, error, onReintentar, cantidadEsqueletos = 8, vacio, etiqueta }) {
  if (error) return <ErrorState onReintentar={onReintentar} />

  if (productos === null) {
    return (
      <div className="grilla-productos" role="status" aria-label="Cargando productos">
        {Array.from({ length: cantidadEsqueletos }, (_, i) => (
          <TarjetaEsqueleto key={i} />
        ))}
      </div>
    )
  }

  if (productos.length === 0) {
    return (
      vacio ?? (
        <EmptyState icono={PackageSearch} titulo="No hay productos para mostrar">
          Vuelve pronto: los vendedores de ANNYS publican productos nuevos con frecuencia.
        </EmptyState>
      )
    )
  }

  return (
    <ul className="grilla-productos lista-limpia" aria-label={etiqueta}>
      {productos.map((p) => (
        <li key={p.id} className="grilla-productos__item">
          <ProductCard producto={p} />
        </li>
      ))}
    </ul>
  )
}
