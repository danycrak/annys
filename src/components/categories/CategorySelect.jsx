import { useId } from 'react'
import { useCategorias } from '@/hooks/useCategorias.js'

/**
 * Selector de categoría para el formulario de productos (Fase 6).
 * - Ofrece solo las categorías ACTIVAS (de la base, vía CategoriasContext).
 * - Si el producto ya tiene una categoría que ahora está inactiva, la muestra como
 *   "(inactiva)" para no perderla, pero no permite elegir otra inactiva.
 *   La base también lo impide (trigger products_category_must_be_active).
 * - El valor es el id real de la categoría ('' = sin categoría).
 * categoriaActual: { id, name } de la categoría guardada del producto, si existe.
 */
export default function CategorySelect({ valor, onCambiar, categoriaActual, error, disabled, etiqueta = 'Categoría' }) {
  const id = useId()
  const { activas, error: errorCarga } = useCategorias()
  const actualInactiva =
    categoriaActual?.id && activas && !activas.some((c) => c.id === categoriaActual.id) ? categoriaActual : null
  const idMensaje = `${id}-mensaje`
  const mensaje = error ?? (errorCarga ? 'No se pudieron cargar las categorías.' : null)

  return (
    <div className={`campo ${mensaje ? 'campo--error' : ''}`}>
      <label className="campo__etiqueta" htmlFor={id}>
        {etiqueta}
      </label>
      <select
        id={id}
        className="campo__control"
        value={valor ?? ''}
        onChange={(e) => onCambiar(e.target.value)}
        disabled={disabled || activas === undefined}
        aria-invalid={Boolean(mensaje)}
        aria-describedby={mensaje || actualInactiva ? idMensaje : undefined}
      >
        <option value="">{activas === undefined ? 'Cargando categorías…' : 'Sin categoría'}</option>
        {actualInactiva && (
          <option value={actualInactiva.id}>{actualInactiva.name} (inactiva)</option>
        )}
        {(activas ?? []).map((c) => (
          <option key={c.id} value={c.id}>
            {c.name}
          </option>
        ))}
      </select>
      {mensaje ? (
        <small id={idMensaje} className="campo__mensaje-error" role="alert">
          {mensaje}
        </small>
      ) : (
        actualInactiva && (
          <small id={idMensaje} className="campo__ayuda">
            La categoría «{actualInactiva.name}» está inactiva: puedes mantenerla o cambiarla por una activa.
          </small>
        )
      )}
    </div>
  )
}
