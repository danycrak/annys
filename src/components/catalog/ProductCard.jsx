import { useState } from 'react'
import { Link } from 'react-router-dom'
import { ImageOff } from 'lucide-react'
import Badge from '@/components/ui/Badge.jsx'
import { formatearPrecio } from '@/utils/format.js'
import { rutaProducto } from '@/routes/paths.js'
import WhatsAppButton from './WhatsAppButton.jsx'
import './ProductCard.css'

/**
 * Tarjeta pública de producto (datos de la vista catalog_products).
 * Nunca recibe ni muestra el costo de adquisición ni el stock exacto.
 */
export default function ProductCard({ producto }) {
  const { id, nombre, descripcion, precio, imagen, categoria, vendedor, destacado, disponible } = producto
  const [imagenFallida, setImagenFallida] = useState(false)
  const ruta = rutaProducto(id)

  return (
    <article className={`tarjeta-producto ${disponible ? '' : 'tarjeta-producto--agotado'}`}>
      <Link to={ruta} className="tarjeta-producto__imagen" tabIndex={-1} aria-hidden="true">
        {imagen && !imagenFallida ? (
          <img src={imagen} alt="" loading="lazy" decoding="async" onError={() => setImagenFallida(true)} />
        ) : (
          <span className="tarjeta-producto__sin-imagen">
            <ImageOff size={28} />
          </span>
        )}
        {destacado && <Badge tono="marca" className="tarjeta-producto__destacado">Destacado</Badge>}
      </Link>
      <div className="tarjeta-producto__cuerpo">
        <span className="tarjeta-producto__categoria">{categoria}</span>
        <h3 className="tarjeta-producto__nombre">
          <Link to={ruta}>{nombre}</Link>
        </h3>
        {descripcion && <p className="tarjeta-producto__descripcion">{descripcion}</p>}
        <p className="tarjeta-producto__vendedor">Vende: {vendedor}</p>
        <div className="tarjeta-producto__pie">
          <p className="tarjeta-producto__precio cifra">{formatearPrecio(precio)}</p>
          {disponible ? <Badge tono="exito">Disponible</Badge> : <Badge tono="error">Agotado</Badge>}
        </div>
        <div className="tarjeta-producto__accion">
          <WhatsAppButton producto={producto} tamano="sm" bloque texto={disponible ? 'Consultar' : 'Preguntar'} />
        </div>
      </div>
    </article>
  )
}
