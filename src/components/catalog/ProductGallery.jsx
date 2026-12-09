import { useState } from 'react'
import { ImageOff } from 'lucide-react'
import './ProductGallery.css'

/**
 * Galería del detalle: imagen grande y miniaturas. Con el teclado, las flechas
 * izquierda/derecha cambian de foto cuando el foco está en las miniaturas.
 */
export default function ProductGallery({ imagenes, nombre }) {
  const [actual, setActual] = useState(0)
  const [fallidas, setFallidas] = useState(() => new Set())
  const visibles = imagenes.filter((img) => !fallidas.has(img.id))
  const indice = Math.min(actual, Math.max(visibles.length - 1, 0))
  const principal = visibles[indice]

  const marcarFallida = (id) => setFallidas((s) => new Set(s).add(id))

  const teclado = (e) => {
    if (e.key !== 'ArrowRight' && e.key !== 'ArrowLeft') return
    e.preventDefault()
    const paso = e.key === 'ArrowRight' ? 1 : -1
    const siguiente = (indice + paso + visibles.length) % visibles.length
    setActual(siguiente)
    e.currentTarget.querySelectorAll('button')[siguiente]?.focus()
  }

  return (
    <div className="galeria">
      <div className="galeria__principal">
        {principal ? (
          <img
            src={principal.url}
            alt={visibles.length > 1 ? `${nombre}, foto ${indice + 1} de ${visibles.length}` : nombre}
            onError={() => marcarFallida(principal.id)}
          />
        ) : (
          <span className="galeria__sin-imagen">
            <ImageOff size={40} aria-hidden="true" />
            <span>Sin fotos por ahora</span>
          </span>
        )}
      </div>

      {visibles.length > 1 && (
        <div className="galeria__miniaturas desplazable-x" role="group" aria-label="Fotos del producto" onKeyDown={teclado}>
          {visibles.map((img, i) => (
            <button
              key={img.id}
              type="button"
              className="galeria__miniatura"
              aria-pressed={i === indice}
              aria-label={`Ver foto ${i + 1}`}
              tabIndex={i === indice ? 0 : -1}
              onClick={() => setActual(i)}
            >
              <img src={img.url} alt="" loading="lazy" onError={() => marcarFallida(img.id)} />
            </button>
          ))}
        </div>
      )}
    </div>
  )
}
