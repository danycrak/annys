import { useId, useMemo, useState } from 'react'
import { Minus, PackageSearch, Plus, Trash2 } from 'lucide-react'
import Button from '@/components/ui/Button.jsx'
import { EmptyState } from '@/components/ui/States.jsx'
import { formatearPrecio } from '@/utils/format.js'

/**
 * Elegir productos propios y cantidades. Solo aparecen productos activos con stock
 * (la base vuelve a comprobarlo al guardar). La cantidad no puede superar el stock.
 * lineas: [{ productId, cantidad }] · productos: listProductosVendibles()
 */
export default function SaleProductSelector({ productos, lineas, onCambiar, error, deshabilitado }) {
  const idBuscar = useId()
  const [texto, setTexto] = useState('')
  const porId = useMemo(() => new Map(productos.map((p) => [p.id, p])), [productos])
  const elegidos = new Set(lineas.map((l) => l.productId))

  const normal = (s) => s.normalize('NFD').replace(/\p{Diacritic}/gu, '').toLowerCase()
  const disponibles = productos.filter(
    (p) => !elegidos.has(p.id) && (!texto.trim() || normal(p.nombre).includes(normal(texto.trim()))),
  )

  const agregar = (p) => {
    onCambiar([...lineas, { productId: p.id, cantidad: '1' }])
    setTexto('')
  }
  const cambiarCantidad = (productId, cantidad) =>
    onCambiar(lineas.map((l) => (l.productId === productId ? { ...l, cantidad } : l)))
  const quitar = (productId) => onCambiar(lineas.filter((l) => l.productId !== productId))
  const sumar = (l, delta) => {
    const p = porId.get(l.productId)
    const n = Math.min(Math.max((parseInt(l.cantidad, 10) || 0) + delta, 1), p?.stock ?? 1)
    cambiarCantidad(l.productId, String(n))
  }

  if (!productos.length) {
    return (
      <EmptyState icono={PackageSearch} titulo="No tienes productos disponibles para vender" compacto>
        Solo se venden productos activos con stock. Revisa tus productos o registra una entrada de inventario.
      </EmptyState>
    )
  }

  return (
    <div className="selector-venta">
      {lineas.length > 0 && (
        <ul className="selector-venta__lineas" aria-label="Productos de la venta">
          {lineas.map((l) => {
            const p = porId.get(l.productId)
            if (!p) return null
            const n = parseInt(l.cantidad, 10)
            const valida = Number.isInteger(n) && String(n) === String(l.cantidad).trim() && n >= 1 && n <= p.stock
            return (
              <li key={l.productId} className="linea-venta">
                <div className="linea-venta__producto">
                  <strong>{p.nombre}</strong>
                  <span className="texto-tenue">
                    {formatearPrecio(p.precio)} c/u · stock {p.stock}
                  </span>
                </div>
                <div className="linea-venta__cantidad">
                  <Button
                    variante="contorno"
                    soloIcono
                    icono={Minus}
                    onClick={() => sumar(l, -1)}
                    disabled={deshabilitado || n <= 1}
                  >
                    Una unidad menos de {p.nombre}
                  </Button>
                  <input
                    type="number"
                    inputMode="numeric"
                    min="1"
                    max={p.stock}
                    step="1"
                    className="campo__control linea-venta__input"
                    aria-label={`Cantidad de ${p.nombre}`}
                    aria-invalid={!valida}
                    value={l.cantidad}
                    onChange={(e) => cambiarCantidad(l.productId, e.target.value)}
                    disabled={deshabilitado}
                  />
                  <Button
                    variante="contorno"
                    soloIcono
                    icono={Plus}
                    onClick={() => sumar(l, 1)}
                    disabled={deshabilitado || n >= p.stock}
                  >
                    Una unidad más de {p.nombre}
                  </Button>
                </div>
                <span className="linea-venta__subtotal cifra">{valida ? formatearPrecio(n * p.precio) : '—'}</span>
                <Button variante="fantasma" soloIcono icono={Trash2} onClick={() => quitar(l.productId)} disabled={deshabilitado}>
                  Quitar {p.nombre}
                </Button>
                {!valida && (
                  <small className="linea-venta__error" role="alert">
                    Escribe un número entero entre 1 y {p.stock}.
                  </small>
                )}
              </li>
            )
          })}
        </ul>
      )}
      {error && (
        <p className="campo__mensaje-error" role="alert">
          {error}
        </p>
      )}

      {lineas.length < productos.length && (
        <div className="selector-venta__agregar">
          <label htmlFor={idBuscar} className="campo__etiqueta">
            Agregar producto
          </label>
          <input
            id={idBuscar}
            type="search"
            className="campo__control"
            placeholder="Busca por nombre"
            value={texto}
            onChange={(e) => setTexto(e.target.value)}
            disabled={deshabilitado}
          />
          <ul className="selector-venta__opciones">
            {disponibles.slice(0, 8).map((p) => (
              <li key={p.id}>
                <button type="button" className="opcion-producto" onClick={() => agregar(p)} disabled={deshabilitado}>
                  <span>
                    <strong>{p.nombre}</strong>
                    <small className="texto-tenue">
                      {p.categoria ? `${p.categoria} · ` : ''}stock {p.stock}
                    </small>
                  </span>
                  <span className="cifra">{formatearPrecio(p.precio)}</span>
                  <Plus size={18} aria-hidden="true" />
                </button>
              </li>
            ))}
            {!disponibles.length && <li className="texto-tenue selector-venta__nada">Ningún producto coincide.</li>}
          </ul>
          {disponibles.length > 8 && (
            <p className="texto-tenue selector-venta__mas">Hay {disponibles.length - 8} más: escribe para filtrar.</p>
          )}
        </div>
      )}
    </div>
  )
}
