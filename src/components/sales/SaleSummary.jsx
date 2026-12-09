import { formatearPrecio } from '@/utils/format.js'

/**
 * Resumen de importes. Es una vista previa: la base recalcula todo con los precios vigentes
 * al guardar (no se puede alterar desde el navegador).
 */
export default function SaleSummary({ subtotal, descuento = 0, total, pagado = 0, titulo = 'Resumen' }) {
  const saldo = Math.max(total - pagado, 0)
  return (
    <aside className="resumen-venta" aria-label={titulo}>
      <h2 className="resumen-venta__titulo">{titulo}</h2>
      <dl>
        <div>
          <dt>Subtotal</dt>
          <dd className="cifra">{formatearPrecio(subtotal)}</dd>
        </div>
        {descuento > 0 && (
          <div>
            <dt>Descuento</dt>
            <dd className="cifra">− {formatearPrecio(descuento)}</dd>
          </div>
        )}
        <div className="resumen-venta__total">
          <dt>Total</dt>
          <dd className="cifra">{formatearPrecio(total)}</dd>
        </div>
        <div>
          <dt>Pagado ahora</dt>
          <dd className="cifra">{formatearPrecio(pagado)}</dd>
        </div>
        <div className={saldo > 0 ? 'resumen-venta__saldo' : undefined}>
          <dt>Saldo pendiente</dt>
          <dd className="cifra">{formatearPrecio(saldo)}</dd>
        </div>
      </dl>
    </aside>
  )
}
