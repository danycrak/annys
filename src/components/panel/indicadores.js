import { HandCoins, Package, PiggyBank, Receipt, TrendingUp, Wallet } from 'lucide-react'
import { formatearPrecio } from '@/utils/format.js'

const pct = (v) => (v === null ? 'Sin ventas' : `Margen ${Math.round(v * 100)} %`)

/** Tarjetas de indicadores a partir de un resumen de getResumenMes(). */
export function tarjetasResumen(r) {
  if (!r) {
    return ['Ventas del mes', 'Ganancia bruta', 'Gastos del mes', 'Ganancia neta', 'Por cobrar', 'Productos activos'].map(
      (titulo) => ({ titulo }),
    )
  }
  return [
    { icono: Receipt, titulo: 'Ventas del mes', valor: formatearPrecio(r.ventas), nota: `${r.numVentas} ${r.numVentas === 1 ? 'venta' : 'ventas'} · ${r.unidadesVendidas} u.` },
    { icono: TrendingUp, titulo: 'Ganancia bruta', valor: formatearPrecio(r.gananciaBruta), nota: pct(r.margen) },
    { icono: Wallet, titulo: 'Gastos del mes', valor: formatearPrecio(r.gastos) },
    {
      icono: PiggyBank,
      titulo: 'Ganancia neta',
      valor: formatearPrecio(r.gananciaNeta),
      nota: 'Bruta menos gastos',
      tono: r.gananciaNeta < 0 ? 'error' : r.gananciaNeta > 0 ? 'exito' : 'normal',
    },
    { icono: HandCoins, titulo: 'Por cobrar', valor: formatearPrecio(r.porCobrar), tono: r.porCobrar > 0 ? 'aviso' : 'normal' },
    { icono: Package, titulo: 'Productos activos', valor: String(r.productosActivos), nota: `${r.unidadesStock} u. en stock` },
  ]
}

