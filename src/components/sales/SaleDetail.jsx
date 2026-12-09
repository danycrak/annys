import { Ban, HandCoins, Undo2 } from 'lucide-react'
import Badge from '@/components/ui/Badge.jsx'
import Button from '@/components/ui/Button.jsx'
import DataTable from '@/components/ui/DataTable.jsx'
import { METODOS_PAGO } from '@/services/salesService.js'
import { formatearFechaHora } from '@/utils/fechas.js'
import { formatearPrecio } from '@/utils/format.js'
import PaymentStatusBadge from './PaymentStatusBadge.jsx'
import '@/components/panel/PanelBloques.css'

/**
 * Detalle de una venta: datos, productos con precio y costo históricos, importes, abonos y
 * devoluciones. Solo lo ven el vendedor dueño y el admin (RLS), por eso incluye costos.
 */
export default function SaleDetail({ venta, onPagar, onDevolver, onAnular, onAnularPago }) {
  const vigente = venta.sale_status === 'completed'
  const pendientes = venta.items.reduce((t, i) => t + i.pendiente, 0)
  const costo = venta.items.reduce((t, i) => t + (i.quantity - i.devuelto) * i.unit_cost, 0)
  const ganancia = venta.net_total - costo

  return (
    <div className="detalle-venta">
      <div className="detalle-venta__cabecera">
        <PaymentStatusBadge venta={venta} />
        <span className="texto-tenue">
          {formatearFechaHora(venta.sale_date)}
          {venta.seller_name ? ` · Vendedor: ${venta.seller_name}` : ''}
        </span>
      </div>

      {vigente && (
        <div className="detalle-venta__acciones">
          {venta.balance > 0 && (
            <Button icono={HandCoins} onClick={onPagar}>
              Registrar pago
            </Button>
          )}
          {pendientes > 0 && (
            <Button variante="contorno" icono={Undo2} onClick={onDevolver}>
              Registrar devolución
            </Button>
          )}
          <Button variante="fantasma" icono={Ban} onClick={onAnular}>
            Anular venta
          </Button>
        </div>
      )}

      <div className="bloques bloques--2">
        <section className="bloque" aria-labelledby="titulo-importes">
          <div className="bloque__cabecera">
            <h2 id="titulo-importes">Importes</h2>
          </div>
          <dl className="datos-venta">
            <div>
              <dt>Subtotal</dt>
              <dd className="cifra">{formatearPrecio(venta.subtotal)}</dd>
            </div>
            {venta.discount > 0 && (
              <div>
                <dt>Descuento</dt>
                <dd className="cifra">− {formatearPrecio(venta.discount)}</dd>
              </div>
            )}
            <div>
              <dt>Total de la venta</dt>
              <dd className="cifra">{formatearPrecio(venta.total)}</dd>
            </div>
            {venta.returned_amount > 0 && (
              <>
                <div>
                  <dt>Devuelto</dt>
                  <dd className="cifra">− {formatearPrecio(venta.returned_amount)}</dd>
                </div>
                <div>
                  <dt>Total neto</dt>
                  <dd className="cifra">{formatearPrecio(venta.net_total)}</dd>
                </div>
              </>
            )}
            <div>
              <dt>Pagado</dt>
              <dd className="cifra">{formatearPrecio(venta.amount_paid)}</dd>
            </div>
            <div className={venta.balance > 0 ? 'datos-venta__destacado' : undefined}>
              <dt>Saldo pendiente</dt>
              <dd className="cifra">{formatearPrecio(venta.balance)}</dd>
            </div>
            <div>
              <dt>Costo de lo vendido</dt>
              <dd className="cifra">{formatearPrecio(costo)}</dd>
            </div>
            <div>
              <dt>Ganancia bruta</dt>
              <dd className="cifra">{formatearPrecio(ganancia)}</dd>
            </div>
          </dl>
          <p className="texto-tenue detalle-venta__privado">Costos y ganancia: solo los ves tú y el administrador.</p>
        </section>

        <section className="bloque" aria-labelledby="titulo-cliente">
          <div className="bloque__cabecera">
            <h2 id="titulo-cliente">Cliente y observaciones</h2>
          </div>
          <dl className="datos-venta">
            <div>
              <dt>Cliente</dt>
              <dd>{venta.customer_name || '—'}</dd>
            </div>
            <div>
              <dt>Teléfono</dt>
              <dd>{venta.customer_phone || '—'}</dd>
            </div>
          </dl>
          <p className="detalle-venta__notas">{venta.notes || <span className="texto-tenue">Sin observaciones.</span>}</p>
        </section>
      </div>

      <section className="bloque detalle-venta__seccion" aria-labelledby="titulo-productos">
        <div className="bloque__cabecera">
          <h2 id="titulo-productos">Productos</h2>
          <p className="texto-tenue">Precio y costo de la fecha de la venta (no cambian si editas el producto).</p>
        </div>
        <DataTable
          titulo="Productos de la venta"
          filas={venta.items}
          columnas={[
            { clave: 'product_name', titulo: 'Producto', principal: true },
            {
              clave: 'quantity',
              titulo: 'Cant.',
              alinear: 'derecha',
              render: (i) => (i.devuelto ? `${i.quantity} (${i.devuelto} dev.)` : i.quantity),
            },
            { clave: 'unit_price', titulo: 'Precio unit.', alinear: 'derecha', render: (i) => formatearPrecio(i.unit_price) },
            { clave: 'unit_cost', titulo: 'Costo unit.', alinear: 'derecha', render: (i) => formatearPrecio(i.unit_cost) },
            { clave: 'line_total', titulo: 'Subtotal', alinear: 'derecha', render: (i) => formatearPrecio(i.line_total) },
          ]}
        />
      </section>

      <section className="bloque detalle-venta__seccion" aria-labelledby="titulo-pagos">
        <div className="bloque__cabecera">
          <h2 id="titulo-pagos">Pagos</h2>
          <p className="texto-tenue">Los pagos no se borran: si uno es un error, se anula con motivo.</p>
        </div>
        {venta.pagos.length ? (
          <ul className="historial-pagos">
            {venta.pagos.map((p) => (
              <li key={p.id} className={p.voided_at ? 'is-anulado' : undefined}>
                <div className="historial-pagos__principal">
                  <strong className="cifra">
                    {p.kind === 'refund' ? '− ' : ''}
                    {formatearPrecio(p.amount)}
                  </strong>
                  <Badge tono={p.kind === 'refund' ? 'aviso' : 'exito'}>{p.kind === 'refund' ? 'Reembolso' : 'Abono'}</Badge>
                  {p.voided_at && <Badge tono="neutro">Anulado</Badge>}
                </div>
                <span className="texto-tenue">
                  {formatearFechaHora(p.paid_at)} · {METODOS_PAGO[p.method] ?? p.method}
                  {p.reference ? ` · Ref. ${p.reference}` : ''}
                  {p.registro?.full_name ? ` · ${p.registro.full_name}` : ''}
                </span>
                {p.notes && <span className="texto-tenue">{p.notes}</span>}
                {p.voided_at && (
                  <span className="texto-tenue">
                    Anulado el {formatearFechaHora(p.voided_at)}
                    {p.anulo?.full_name ? ` por ${p.anulo.full_name}` : ''}: {p.void_reason}
                  </span>
                )}
                {vigente && p.kind === 'payment' && !p.voided_at && (
                  <Button variante="fantasma" tamano="sm" onClick={() => onAnularPago(p)} className="historial-pagos__anular">
                    Anular pago
                  </Button>
                )}
              </li>
            ))}
          </ul>
        ) : (
          <p className="texto-tenue">Aún no hay pagos registrados.</p>
        )}
      </section>

      {venta.devoluciones.length > 0 && (
        <section className="bloque detalle-venta__seccion" aria-labelledby="titulo-devoluciones">
          <div className="bloque__cabecera">
            <h2 id="titulo-devoluciones">Devoluciones y anulaciones</h2>
          </div>
          <ul className="historial-pagos">
            {venta.devoluciones.map((d) => (
              <li key={d.id}>
                <div className="historial-pagos__principal">
                  <Badge tono="neutro">{d.kind === 'cancellation' ? 'Anulación' : 'Devolución'}</Badge>
                  <strong className="cifra">− {formatearPrecio(d.returned_amount)}</strong>
                  {d.refund_amount > 0 && (
                    <span className="texto-tenue">(reembolso {formatearPrecio(d.refund_amount)})</span>
                  )}
                </div>
                <span className="texto-tenue">
                  {formatearFechaHora(d.created_at)}
                  {d.responsable?.full_name ? ` · ${d.responsable.full_name}` : ''} · Motivo: {d.reason}
                </span>
                <span className="texto-tenue">
                  {d.items
                    .map((ri) => {
                      const item = venta.items.find((i) => i.id === ri.sale_item_id)
                      return `${ri.quantity} × ${item?.product_name ?? 'producto'}`
                    })
                    .join(', ')}
                </span>
              </li>
            ))}
          </ul>
        </section>
      )}
    </div>
  )
}
