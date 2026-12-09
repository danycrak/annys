import { useId, useState } from 'react'
import { ChevronDown, RotateCcw, SlidersHorizontal } from 'lucide-react'
import Button from '@/components/ui/Button.jsx'
import { useMediaQuery } from '@/hooks/useMediaQuery.js'
import { DISPONIBILIDAD, ORDENES, aPrecio } from '@/services/catalogService.js'
import './FilterBar.css'

/** Rango de precio: se aplica al pulsar «Aplicar» o Enter (no consulta en cada tecla). */
function FiltroPrecio({ min, max, onCambiar }) {
  const id = useId()
  const [desde, setDesde] = useState(min)
  const [hasta, setHasta] = useState(max)
  const [error, setError] = useState(null)

  const aplicar = (e) => {
    e.preventDefault()
    const a = aPrecio(desde)
    const b = aPrecio(hasta)
    if ((desde && a === null) || (hasta && b === null)) return setError('Escribe precios válidos.')
    if (a !== null && b !== null && a > b) return setError('El mínimo no puede ser mayor que el máximo.')
    setError(null)
    onCambiar({ min: a === null ? '' : String(a), max: b === null ? '' : String(b) })
  }

  return (
    <form className="filtros__precio" onSubmit={aplicar} aria-label="Filtrar por precio" noValidate>
      <span className="filtros__etiqueta">Precio (USD)</span>
      <label className="solo-lectores" htmlFor={`${id}-min`}>Precio mínimo</label>
      <input
        id={`${id}-min`}
        inputMode="decimal"
        placeholder="Desde"
        value={desde}
        onChange={(e) => setDesde(e.target.value)}
        aria-invalid={Boolean(error)}
        aria-describedby={error ? `${id}-error` : undefined}
      />
      <span aria-hidden="true">–</span>
      <label className="solo-lectores" htmlFor={`${id}-max`}>Precio máximo</label>
      <input
        id={`${id}-max`}
        inputMode="decimal"
        placeholder="Hasta"
        value={hasta}
        onChange={(e) => setHasta(e.target.value)}
        aria-invalid={Boolean(error)}
        aria-describedby={error ? `${id}-error` : undefined}
      />
      <Button type="submit" variante="contorno" tamano="sm">
        Aplicar
      </Button>
      {error && (
        <small id={`${id}-error`} className="filtros__error" role="alert">
          {error}
        </small>
      )}
    </form>
  )
}

/**
 * Filtros del catálogo: categorías dinámicas (chips), vendedor, disponibilidad, precio y orden.
 * Componente controlado: el estado vive en la URL de la página (se puede compartir una búsqueda).
 */
export default function FilterBar({
  categorias,
  vendedores = [],
  categoriaId,
  vendedorId = '',
  orden,
  disponibilidad = 'disponibles',
  precioMin = '',
  precioMax = '',
  onCambiar,
  onLimpiar,
  hayFiltros = false,
  total,
}) {
  const idOrden = useId()
  const idVendedor = useId()
  const idDisp = useId()
  const idPanel = useId()
  // En el celular los filtros se pliegan para que los productos aparezcan enseguida.
  const celular = useMediaQuery('(max-width: 599px)')
  const [abierto, setAbierto] = useState(false)
  const activos =
    (vendedorId ? 1 : 0) + (disponibilidad !== 'disponibles' ? 1 : 0) + (precioMin || precioMax ? 1 : 0) + (orden !== 'novedades' ? 1 : 0)
  const mostrar = !celular || abierto

  return (
    <div className="filtros">
      <div className="filtros__categorias desplazable-x" role="group" aria-label="Filtrar por categoría">
        <button
          type="button"
          className="filtros__chip"
          aria-pressed={!categoriaId}
          onClick={() => onCambiar({ categoria: '' })}
        >
          Todas
        </button>
        {categorias.map((c) => (
          <button
            key={c.id}
            type="button"
            className="filtros__chip"
            aria-pressed={categoriaId === c.id}
            onClick={() => onCambiar({ categoria: c.id })}
          >
            {c.name}
          </button>
        ))}
      </div>

      {celular && (
        <button
          type="button"
          className="filtros__plegar"
          aria-expanded={abierto}
          aria-controls={idPanel}
          onClick={() => setAbierto((a) => !a)}
        >
          <SlidersHorizontal size={18} aria-hidden="true" />
          Filtros y orden{activos ? ` (${activos})` : ''}
          <ChevronDown size={18} aria-hidden="true" className={abierto ? 'filtros__giro' : undefined} />
        </button>
      )}

      <div className="filtros__selectores" id={idPanel} hidden={!mostrar}>
        {vendedores.length > 1 && (
          <div className="filtros__orden">
            <label htmlFor={idVendedor}>Vendedor</label>
            <select id={idVendedor} value={vendedorId} onChange={(e) => onCambiar({ vendedor: e.target.value })}>
              <option value="">Todos</option>
              {vendedores.map((v) => (
                <option key={v.id} value={v.id}>
                  {v.full_name}
                </option>
              ))}
            </select>
          </div>
        )}
        <div className="filtros__orden">
          <label htmlFor={idDisp}>Disponibilidad</label>
          <select
            id={idDisp}
            value={disponibilidad}
            onChange={(e) => onCambiar({ disponibilidad: e.target.value === 'disponibles' ? '' : e.target.value })}
          >
            {Object.entries(DISPONIBILIDAD).map(([valor, texto]) => (
              <option key={valor} value={valor}>
                {texto}
              </option>
            ))}
          </select>
        </div>
        <div className="filtros__orden">
          <label htmlFor={idOrden}>Ordenar por</label>
          <select id={idOrden} value={orden} onChange={(e) => onCambiar({ orden: e.target.value })}>
            {Object.entries(ORDENES).map(([valor, { texto }]) => (
              <option key={valor} value={valor}>
                {texto}
              </option>
            ))}
          </select>
        </div>
        <FiltroPrecio key={`${precioMin}|${precioMax}`} min={precioMin} max={precioMax} onCambiar={onCambiar} />
      </div>

      <div className="filtros__fila">
        <p className="filtros__resumen" aria-live="polite">
          {total === null ? 'Buscando…' : `${total} ${total === 1 ? 'producto' : 'productos'}`}
          <span className={disponibilidad === 'todos' ? 'filtros__agotados' : 'filtros__disponibles'}>
            {disponibilidad === 'todos' ? 'Incluye agotados' : 'Solo disponibles'}
          </span>
        </p>
        {hayFiltros && (
          <Button variante="fantasma" tamano="sm" icono={RotateCcw} onClick={onLimpiar}>
            Limpiar filtros
          </Button>
        )}
      </div>
    </div>
  )
}
