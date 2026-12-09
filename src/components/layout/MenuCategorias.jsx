import { createElement, useEffect, useId, useRef, useState } from 'react'
import { Link } from 'react-router-dom'
import { ChevronDown } from 'lucide-react'
import { iconoCategoria } from '@/components/catalog/iconoCategoria.js'
import { useCategorias } from '@/hooks/useCategorias.js'
import { PATHS, rutaCatalogo } from '@/routes/paths.js'

/**
 * "Categorías" del menú principal: lista desplegable con las categorías ACTIVAS de la base.
 * En escritorio es un menú flotante; dentro del menú móvil se despliega en línea.
 * Se cierra con Esc, al hacer clic fuera o al navegar (Header lo vuelve a montar con otra key).
 */
export default function MenuCategorias() {
  const { activas, error } = useCategorias()
  const [abierto, setAbierto] = useState(false)
  const ref = useRef(null)
  const idLista = useId()

  useEffect(() => {
    if (!abierto) return
    const fuera = (e) => ref.current && !ref.current.contains(e.target) && setAbierto(false)
    const tecla = (e) => {
      if (e.key !== 'Escape') return
      e.stopPropagation()
      setAbierto(false)
    }
    document.addEventListener('pointerdown', fuera)
    document.addEventListener('keydown', tecla)
    return () => {
      document.removeEventListener('pointerdown', fuera)
      document.removeEventListener('keydown', tecla)
    }
  }, [abierto])

  return (
    <div className="menu-categorias" ref={ref}>
      <button
        type="button"
        className="header__enlace menu-categorias__boton"
        aria-expanded={abierto}
        aria-controls={idLista}
        onClick={() => setAbierto((v) => !v)}
      >
        Categorías
        <ChevronDown size={16} aria-hidden="true" className="menu-categorias__flecha" />
      </button>
      {abierto && (
        <ul id={idLista} className="menu-categorias__lista lista-limpia">
          {error ? (
            <li className="menu-categorias__nota">No se pudieron cargar las categorías.</li>
          ) : activas === undefined ? (
            <li className="menu-categorias__nota">Cargando…</li>
          ) : activas.length === 0 ? (
            <li className="menu-categorias__nota">Aún no hay categorías publicadas.</li>
          ) : (
            activas.map((c) => (
              <li key={c.id}>
                <Link to={rutaCatalogo({ categoria: c.id })} className="menu-categorias__enlace">
                  {createElement(iconoCategoria(c), { size: 18, 'aria-hidden': true })}
                  {c.name}
                </Link>
              </li>
            ))
          )}
          <li className="menu-categorias__todas">
            <Link to={PATHS.catalogo} className="menu-categorias__enlace">
              Ver todo el catálogo
            </Link>
          </li>
        </ul>
      )}
    </div>
  )
}
