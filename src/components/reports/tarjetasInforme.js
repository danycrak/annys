import { Banknote, HandCoins, PiggyBank, Receipt, ShoppingBag, TrendingUp, Wallet } from 'lucide-react'
import { formatearPrecio } from '@/utils/format.js'

/** Tarjetas de indicadores a partir de un resumen de report_summary (r normalizado). */
export function tarjetasInforme(r) {
  const ventas = r?.completed_count ?? 0
  return [
    {
      icono: Receipt,
      titulo: 'Ventas netas',
      valor: r && formatearPrecio(r.net_sales),
      nota: r && `${ventas} ${ventas === 1 ? 'venta' : 'ventas'} · ${r.units_sold} u.`,
    },
    { icono: ShoppingBag, titulo: 'Costo de ventas', valor: r && formatearPrecio(r.cost_of_sales) },
    {
      icono: TrendingUp,
      titulo: 'Ganancia bruta',
      valor: r && formatearPrecio(r.gross_profit),
      nota: r && (r.margin_pct === null || r.margin_pct === undefined ? 'Sin ventas' : `Margen ${r.margin_pct} %`),
    },
    { icono: Wallet, titulo: 'Gastos', valor: r && formatearPrecio(r.expenses) },
    {
      icono: PiggyBank,
      titulo: 'Resultado',
      valor: r && formatearPrecio(r.result),
      nota: 'Ganancia bruta − gastos',
      tono: !r ? 'normal' : r.result < 0 ? 'error' : r.result > 0 ? 'exito' : 'normal',
    },
    {
      icono: Banknote,
      titulo: 'Dinero cobrado',
      valor: r && formatearPrecio(r.collected),
      nota:
        r &&
        (r.refunds > 0
          ? `Pagos ${formatearPrecio(r.payments)} − reembolsos ${formatearPrecio(r.refunds)}`
          : 'Por fecha de pago'),
    },
    {
      icono: HandCoins,
      titulo: 'Saldo pendiente',
      valor: r && formatearPrecio(r.pending_period),
      nota: r && `De las ventas del periodo · total por cobrar ${formatearPrecio(r.pending_total)}`,
      tono: r?.pending_period > 0 ? 'aviso' : 'normal',
    },
  ]
}
