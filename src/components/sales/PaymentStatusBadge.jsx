import Badge from '@/components/ui/Badge.jsx'
import { ESTADOS_PAGO, ESTADOS_VENTA } from '@/services/salesService.js'

/**
 * Estado de una venta en una sola insignia: si está devuelta o anulada se muestra eso;
 * si está vigente, el estado de pago. Con devolución parcial se añade una segunda insignia.
 */
export default function PaymentStatusBadge({ venta }) {
  if (venta.sale_status !== 'completed') {
    const e = ESTADOS_VENTA[venta.sale_status]
    return <Badge tono={e?.tono}>{e?.texto ?? venta.sale_status}</Badge>
  }
  const p = ESTADOS_PAGO[venta.payment_status]
  return (
    <span className="insignias-venta">
      <Badge tono={p?.tono}>{p?.texto ?? venta.payment_status}</Badge>
      {venta.has_partial_return && <Badge tono="info">Devolución parcial</Badge>}
    </span>
  )
}
