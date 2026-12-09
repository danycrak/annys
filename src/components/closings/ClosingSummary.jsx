import EstadoResultados from '@/components/reports/EstadoResultados.jsx'
import HBarChart from '@/components/reports/HBarChart.jsx'
import DataTable from '@/components/ui/DataTable.jsx'
import { formatearPrecio } from '@/utils/format.js'
import '@/components/panel/PanelBloques.css'
import '@/components/reports/Informes.css'
import '@/pages/panel/ReportsPage.css'

const n = (v) => (v === null || v === undefined ? 0 : Number(v))

function Datos({ filas }) {
  return (
    <dl className="datos-informe">
      {filas.map(([t, v]) => (
        <div key={t}>
          <dt>{t}</dt>
          <dd className="cifra">{v}</dd>
        </div>
      ))}
    </dl>
  )
}

/**
 * Resumen de un cierre mensual (vista previa o snapshot guardado, versión 2):
 * general, comercial, gastos, inventario, productos y resultado final.
 * f: cifras de closing_figures / snapshot.
 */
export default function ClosingSummary({ f }) {
  const inv = f.inventory ?? {}
  const gastos = Object.entries(f.expenses_by_category ?? {}).map(([categoria, total]) => ({
    id: categoria,
    etiqueta: categoria,
    valor: n(total),
  }))
  const productos = (f.products ?? []).map((p) => ({ ...p, revenue: n(p.revenue), cost: n(p.cost), profit: n(p.profit) }))

  return (
    <div className="cierre-detalle">
      <div className="bloques bloques--2">
        <div className="bloque">
          <h2>Resumen general</h2>
          <EstadoResultados
            r={{
              gross_sales: n(f.gross_sales),
              returns: n(f.returns),
              net_sales: n(f.net_sales),
              cost_of_sales: n(f.cost_of_sales),
              gross_profit: n(f.gross_profit),
              expenses: n(f.expenses),
              result: n(f.result),
            }}
          />
        </div>
        <div className="bloque">
          <h2>Resumen comercial</h2>
          <Datos
            filas={[
              ['Ventas', n(f.completed_count)],
              ['Unidades vendidas (netas)', n(f.units_sold)],
              ['Ticket promedio', f.avg_ticket === null || f.avg_ticket === undefined ? '—' : formatearPrecio(f.avg_ticket)],
              ['Margen bruto', f.margin_pct === null || f.margin_pct === undefined ? '—' : `${f.margin_pct} %`],
              ['Descuentos concedidos', formatearPrecio(f.discounts)],
              ['Ventas devueltas / anuladas', `${n(f.returned_count)} / ${n(f.cancelled_count)}`],
              ['Pagos recibidos en el mes', formatearPrecio(f.payments)],
              ['Reembolsos del mes', formatearPrecio(f.refunds)],
              ['Dinero cobrado neto', formatearPrecio(f.collected)],
              ['Saldo pendiente al cierre del mes', formatearPrecio(f.pending_at_period_end)],
            ]}
          />
        </div>
        <div className="bloque">
          <h2>Gastos</h2>
          <HBarChart filas={gastos} color="#8a5a00" vacio="Sin gastos en este mes." />
          <p className="texto-tenue" style={{ marginBottom: 0 }}>
            Total: <strong className="cifra">{formatearPrecio(f.expenses)}</strong>
          </p>
        </div>
        <div className="bloque">
          <h2>Inventario al fin del mes</h2>
          <Datos
            filas={[
              ['Productos registrados', n(inv.products_registered)],
              ['Productos activos', n(inv.products_active)],
              ['Unidades en stock', n(inv.units_in_stock)],
              ['Productos agotados', n(inv.out_of_stock)],
              ['Productos con stock bajo', n(inv.low_stock)],
              ['Valor a costo', formatearPrecio(inv.value_at_cost)],
            ]}
          />
          <p className="texto-tenue" style={{ fontSize: 'var(--texto-xs)', marginBottom: 0 }}>
            Stock reconstruido al último día del mes; valorizado con el costo vigente el día del cierre.
          </p>
        </div>
      </div>

      <div className="bloque" style={{ marginBottom: 'var(--espacio-4)' }}>
        <h2>Productos vendidos</h2>
        <DataTable
          titulo="Productos vendidos en el mes"
          filas={productos}
          claveFila={(p) => p.product_id}
          columnas={[
            { clave: 'product_name', titulo: 'Producto', principal: true },
            { clave: 'units', titulo: 'Unidades', alinear: 'derecha' },
            { clave: 'revenue', titulo: 'Ingreso neto', alinear: 'derecha', render: (p) => formatearPrecio(p.revenue) },
            { clave: 'cost', titulo: 'Costo', alinear: 'derecha', render: (p) => formatearPrecio(p.cost) },
            { clave: 'profit', titulo: 'Ganancia', alinear: 'derecha', render: (p) => formatearPrecio(p.profit) },
          ]}
          vacio={<p className="texto-tenue">No hubo ventas en este mes.</p>}
        />
      </div>

      <div className="bloque">
        <h2>Resultado final</h2>
        <p style={{ margin: 0, fontSize: 'var(--texto-lg)' }}>
          <strong className={`cifra ${n(f.result) < 0 ? 'texto-error' : ''}`}>{formatearPrecio(f.result)}</strong>{' '}
          <span className="texto-tenue">
            {n(f.result) < 0 ? 'de pérdida' : 'de ganancia'} después de gastos.
          </span>
        </p>
      </div>
    </div>
  )
}
