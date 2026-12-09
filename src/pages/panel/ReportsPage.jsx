import { useCallback } from 'react'
import { Download, Printer } from 'lucide-react'
import SellerFilter from '@/components/panel/SellerFilter.jsx'
import BarChart from '@/components/reports/BarChart.jsx'
import EstadoResultados from '@/components/reports/EstadoResultados.jsx'
import HBarChart from '@/components/reports/HBarChart.jsx'
import PeriodFilter from '@/components/reports/PeriodFilter.jsx'
import ReportsNav from '@/components/reports/ReportsNav.jsx'
import { tarjetasInforme } from '@/components/reports/tarjetasInforme.js'
import Button from '@/components/ui/Button.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import StatCard from '@/components/ui/StatCard.jsx'
import { ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { useDatos } from '@/hooks/useDatos.js'
import { useFiltrosInforme } from '@/hooks/useFiltrosInforme.js'
import { listSellers } from '@/services/panelService.js'
import { getGastosPorCategoria, getResumen, getSerie } from '@/services/reportsService.js'
import { descargarCsv, nombreArchivo } from '@/utils/csv.js'
import { formatearPrecio } from '@/utils/format.js'
import { agrupacion, etiquetaFecha, textoPeriodo } from '@/utils/periodos.js'
import '@/components/panel/PanelBloques.css'
import '@/components/panel/PanelFiltros.css'
import '@/components/reports/Informes.css'
import '@/components/ui/StatCard.css'
import './ReportsPage.css'

export default function ReportsPage() {
  const { esAdmin, preset, periodo, vendedorId, hoy, cambiar } = useFiltrosInforme()
  const { profile } = useAuth()
  const { desde, hasta } = periodo
  const grano = agrupacion(periodo)

  const datos = useDatos(
    useCallback(
      () =>
        Promise.all([
          getResumen({ desde, hasta, vendedorId }),
          getSerie({ desde, hasta, vendedorId, grano }),
          getGastosPorCategoria({ desde, hasta, vendedorId }),
          esAdmin ? listSellers() : Promise.resolve([]),
        ]),
      [desde, hasta, vendedorId, grano, esAdmin],
    ),
    [desde, hasta, vendedorId, grano, esAdmin],
  )
  const [r, serie, gastos, vendedores] = datos.datos ?? []
  const nombreVendedor = esAdmin ? vendedores?.find((v) => v.id === vendedorId)?.full_name : profile?.full_name
  const alcance = esAdmin && !vendedorId ? 'Toda la tienda' : (nombreVendedor ?? '')

  const exportar = () => {
    const filas = [
      ['Periodo', textoPeriodo(periodo)],
      ['Alcance', alcance],
      ['Ventas brutas', r.gross_sales],
      ['Devoluciones', r.returns],
      ['Ventas netas', r.net_sales],
      ['Costo de ventas', r.cost_of_sales],
      ['Ganancia bruta', r.gross_profit],
      ['Gastos', r.expenses],
      ['Resultado', r.result],
      ['Margen %', r.margin_pct ?? ''],
      ['Ventas (número)', r.completed_count],
      ['Ventas devueltas', r.returned_count],
      ['Ventas anuladas', r.cancelled_count],
      ['Unidades vendidas', r.units_sold],
      ['Ticket promedio', r.avg_ticket ?? ''],
      ['Pagos recibidos', r.payments],
      ['Reembolsos', r.refunds],
      ['Dinero cobrado', r.collected],
      ['Saldo pendiente (ventas del periodo)', r.pending_period],
      ['Total por cobrar', r.pending_total],
    ]
    descargarCsv(
      nombreArchivo('resumen', periodo, alcance),
      [
        { titulo: 'Concepto', valor: (f) => f[0] },
        { titulo: 'Valor', valor: (f) => f[1] },
      ],
      filas,
    )
  }

  const exportarSerie = () =>
    descargarCsv(
      nombreArchivo(grano === 'month' ? 'serie-mensual' : 'serie-diaria', periodo, alcance),
      [
        { titulo: grano === 'month' ? 'Mes' : 'Día', valor: (f) => f.fecha },
        { titulo: 'Ventas netas', valor: (f) => f.ventas },
        { titulo: 'Costo de ventas', valor: (f) => f.costo },
        { titulo: 'Ganancia bruta', valor: (f) => f.ganancia },
        { titulo: 'Dinero cobrado', valor: (f) => f.cobrado },
        { titulo: 'Gastos', valor: (f) => f.gastos },
        { titulo: 'Número de ventas', valor: (f) => f.numVentas },
      ],
      serie,
    )

  return (
    <section>
      <PageHeader
        titulo="Informes"
        descripcion={`${textoPeriodo(periodo)} · ${alcance}`}
        acciones={
          <div className="acciones-informe no-imprimir">
            <Button variante="contorno" tamano="sm" icono={Download} onClick={exportar} disabled={!r}>
              Exportar CSV
            </Button>
            <Button variante="contorno" tamano="sm" icono={Printer} onClick={() => window.print()} disabled={!r}>
              Imprimir / PDF
            </Button>
          </div>
        }
      />
      <ReportsNav esAdmin={esAdmin} />

      <div className="barra-filtros no-imprimir">
        <PeriodFilter preset={preset} periodo={periodo} hoy={hoy} onCambiar={cambiar} />
        {esAdmin && <SellerFilter valor={vendedorId} onCambiar={(v) => cambiar({ vendedor: v })} />}
      </div>

      {datos.error ? (
        <ErrorState onReintentar={datos.recargar} titulo="No se pudo calcular el informe" />
      ) : !r ? (
        <LoadingState texto="Calculando el informe…" />
      ) : (
        <>
          <div className="indicadores">
            {tarjetasInforme(r).map((t) => (
              <StatCard key={t.titulo} {...t} />
            ))}
          </div>

          <div className="bloque" style={{ marginBottom: 'var(--espacio-6)' }}>
            <div className="bloque__cabecera">
              <h2>Evolución {grano === 'month' ? 'mensual' : 'diaria'}</h2>
              <Button variante="fantasma" tamano="sm" icono={Download} onClick={exportarSerie} className="no-imprimir">
                CSV
              </Button>
            </div>
            <BarChart
              titulo={`Ventas netas, ganancia bruta y dinero cobrado por ${grano === 'month' ? 'mes' : 'día'}`}
              datos={serie.map((s) => ({ ...s, etiqueta: etiquetaFecha(s.fecha, grano) }))}
              series={[
                { clave: 'ventas', nombre: 'Ventas netas', color: '#b0306e' },
                { clave: 'ganancia', nombre: 'Ganancia bruta', color: '#1e7a4c' },
                { clave: 'cobrado', nombre: 'Cobrado', color: '#1f5fa8' },
              ]}
              vacio="Sin ventas ni cobros en este periodo."
            />
          </div>

          <div className="bloques bloques--2">
            <div className="bloque">
              <div className="bloque__cabecera">
                <h2>Estado de resultados</h2>
              </div>
              <EstadoResultados r={r} />
            </div>
            <div className="bloque">
              <div className="bloque__cabecera">
                <h2>Gastos por categoría</h2>
              </div>
              <HBarChart
                filas={gastos.map((g) => ({
                  id: g.categoria,
                  etiqueta: g.categoria,
                  valor: g.total,
                  nota: `${g.cantidad} ${g.cantidad === 1 ? 'gasto' : 'gastos'}`,
                }))}
                color="#8a5a00"
                vacio="Sin gastos registrados en este periodo."
              />
              <dl className="datos-informe" style={{ marginTop: 'var(--espacio-4)' }}>
                <div>
                  <dt>Ticket promedio</dt>
                  <dd className="cifra">{r.avg_ticket === null ? '—' : formatearPrecio(r.avg_ticket)}</dd>
                </div>
                <div>
                  <dt>Descuentos concedidos</dt>
                  <dd className="cifra">{formatearPrecio(r.discounts)}</dd>
                </div>
                <div>
                  <dt>Ventas devueltas / anuladas</dt>
                  <dd className="cifra">
                    {r.returned_count} / {r.cancelled_count}
                  </dd>
                </div>
              </dl>
            </div>
          </div>

          <div className="informe-pie">
            <strong>Cómo se calcula</strong>
            <ul>
              <li>Ventas, costo y ganancia usan la fecha de la venta; las devoluciones se restan del mes de la venta.</li>
              <li>Dinero cobrado usa la fecha real de cada pago (un abono de hoy a una venta antigua cuenta hoy).</li>
              <li>Gastos usan la fecha del gasto. Comprar mercadería no es gasto: su costo entra al venderla.</li>
              <li>Días completos en hora de Ecuador (UTC−5). Las ventas anuladas no cuentan.</li>
            </ul>
          </div>
        </>
      )}
    </section>
  )
}
