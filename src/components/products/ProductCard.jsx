import { Link } from 'react-router-dom'
import { ImageOff } from 'lucide-react'
import { rutaEditarProducto } from '@/routes/paths.js'

/**
 * Tarjeta compacta de producto para el panel (foto + nombre + detalles).
 * La tarjeta pública del catálogo es components/catalog/ProductCard.jsx.
 */
export default function ProductCard({ producto, conEnlace = true }) {
  const nombre = conEnlace ? (
    <Link to={rutaEditarProducto(producto.id)} className="miniatura-producto__enlace">
      {producto.nombre}
    </Link>
  ) : (
    <span>{producto.nombre}</span>
  )
  return (
    <span className="miniatura-producto">
      {producto.imagen ? (
        <img className="miniatura-producto__img" src={producto.imagen} alt="" loading="lazy" />
      ) : (
        <span className="miniatura-producto__img" aria-hidden="true">
          <ImageOff size={18} />
        </span>
      )}
      <span className="miniatura-producto__nombre">
        {nombre}
        {producto.destacado && <small className="texto-tenue">Destacado</small>}
      </span>
    </span>
  )
}
