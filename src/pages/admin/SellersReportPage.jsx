import { useCallback } from 'react'
import { Download, Printer, Users } from 'lucide-react'
import HBarChart from '@/components/reports/HBarChart.jsx'
import PeriodFilter from '@/components/reports/PeriodFilter.jsx'
import ReportsNav from '@/components/reports/ReportsNav.jsx'
import Button from '@/components/ui/Button.jsx'
import DataTable from '@/components/ui/DataTable.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useDatos } from '@/hooks/useDatos.js'
import { useFiltrosInforme } from '@/hooks/useFiltrosInforme.js'
import { getComparativaVendedores } from '@/services/reportsService.js'
import { descargarCsv, nombreArchivo } from '@/utils/csv.js'
import { formatearPrecio } from '@/utils/format.js'
import { textoPeriodo } from '@/utils/periodos.js'
import '@/components/panel/PanelBloques.css'
import '@/components/panel/PanelFiltros.css'
import '@/components/reports/Informes.css'

/** Comparativa de vendedores (solo admin: la base rechaza a los vendedores). */
export default function SellersReportPage() {
  const { preset, periodo, hoy, cambiar } = useFiltrosInforme()
  const { desde, hasta } = periodo
  const datos = useDatos(useCallback(() => getComparativaVendedores({ desde, hasta }), [desde, hasta]), [desde, hasta])
  const filas = (datos.datos ?? []).filter((v) => v.activo || v.sales_count > 0 || v.expenses > 0 || v.collected !== 0)

  const exportar = () =>
    descargarCsv(
      nombreArchivo('vendedores', periodo),
      [
        { titulo: 'Vendedor', valor: (v) => v.nombre },
        { titulo: 'Ventas (número)', valor: (v) => v.completed_count },
        { titulo: 'Unidades', valor: (v) => v.units_sold },
        { titulo: 'Ventas netas', valor: (v) => v.net_sales },
        { titulo: 'Costo de ventas', valor: (v) => v.cost_of_sales },
        { titulo: 'Ganancia bruta', valor: (v) => v.gross_profit },
        { titulo: 'Margen %', valor: (v) => v.margin_pct ?? '' },
        { titulo: 'Gastos', valor: (v) => v.expenses },
        { titulo: 'Resultado', valor: (v) => v.result },
        { titulo: 'Dinero cobrado', valor: (v) => v.collected },
        { titulo: 'Saldo pendiente (ventas del periodo)', valor: (v) => v.pending_period },
      ],
      filas,
    )

  return (
    <section>
      <PageHeader
        titulo="Comparativa de vendedores"
        descripcion={`${textoPeriodo(periodo)}. Cada fila es independiente: no se mezclan ventas ni gastos.`}
        acciones={
          <div className="acciones-informe no-imprimir">
            <Button variante="contorno" tamano="sm" icono={Download} onClick={exportar} disabled={!filas.length}>
              Exportar CSV
            </Button>
            <Button variante="contorno" tamano="sm" icono={Printer} onClick={() => window.print()}>
              Imprimir
            </Button>
          </div>
        }
      />
      <ReportsNav esAdmin />
      <div className="barra-filtros no-imprimir">
        <PeriodFilter preset={preset} periodo={periodo} hoy={hoy} onCambiar={cambiar} />
      </div>

      {datos.error ? (
        <ErrorState onReintentar={datos.recargar} titulo="No se pudo cargar la comparativa" />
      ) : datos.datos === undefined ? (
        <LoadingState texto="Comparando vendedores…" />
      ) : (
        <>
          <div className="bloques bloques--2">
            <div className="bloque">
              <HBarChart
                titulo="Ventas netas"
                filas={filas.map((v) => ({ id: v.id, etiqueta: v.nombre, valor: v.net_sales }))}
              />
            </div>
            <div className="bloque">
              <HBarChart
                titulo="Resultado (ganancia bruta − gastos)"
                filas={filas.map((v) => ({ id: v.id, etiqueta: v.nombre, valor: v.result }))}
                color="#1e7a4c"
              />
            </div>
          </div>
          <DataTable
            titulo="Resultados por vendedor"
            filas={filas}
            columnas={[
              { clave: 'nombre', titulo: 'Vendedor', principal: true, render: (v) => `${v.nombre}${v.activo ? '' : ' (inactivo)'}` },
              { clave: 'completed_count', titulo: 'Ventas', alinear: 'derecha' },
              { clave: 'net_sales', titulo: 'Netas', alinear: 'derecha', render: (v) => formatearPrecio(v.net_sales) },
              { clave: 'cost_of_sales', titulo: 'Costo', alinear: 'derecha', ocultarEnMovil: true, render: (v) => formatearPrecio(v.cost_of_sales) },
              { clave: 'gross_profit', titulo: 'Bruta', alinear: 'derecha', render: (v) => formatearPrecio(v.gross_profit) },
              { clave: 'expenses', titulo: 'Gastos', alinear: 'derecha', render: (v) => formatearPrecio(v.expenses) },
              {
                clave: 'result',
                titulo: 'Resultado',
                alinear: 'derecha',
                render: (v) => <strong className={v.result < 0 ? 'texto-error' : undefined}>{formatearPrecio(v.result)}</strong>,
              },
              { clave: 'collected', titulo: 'Cobrado', alinear: 'derecha', render: (v) => formatearPrecio(v.collected) },
              { clave: 'pending_period', titulo: 'Pendiente', alinear: 'derecha', render: (v) => formatearPrecio(v.pending_period) },
            ]}
            vacio={
              <EmptyState icono={Users} titulo="Sin vendedores con actividad">
                No hay datos en este periodo.
              </EmptyState>
            }
          />
        </>
      )}
    </section>
  )
}
