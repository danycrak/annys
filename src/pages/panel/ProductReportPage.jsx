import { useCallback, useState } from 'react'
import { Download, PackageSearch, Printer } from 'lucide-react'
import SelectFilter from '@/components/panel/SelectFilter.jsx'
import SellerFilter from '@/components/panel/SellerFilter.jsx'
import HBarChart from '@/components/reports/HBarChart.jsx'
import PeriodFilter from '@/components/reports/PeriodFilter.jsx'
import ReportsNav from '@/components/reports/ReportsNav.jsx'
import Button from '@/components/ui/Button.jsx'
import DataTable from '@/components/ui/DataTable.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useCategorias } from '@/hooks/useCategorias.js'
import { useDatos } from '@/hooks/useDatos.js'
import { useFiltrosInforme } from '@/hooks/useFiltrosInforme.js'
import { VISTAS_PRODUCTOS, filtrarProductos, getProductos } from '@/services/reportsService.js'
import { descargarCsv, nombreArchivo } from '@/utils/csv.js'
import { formatearFecha } from '@/utils/fechas.js'
import { formatearPrecio } from '@/utils/format.js'
import { textoPeriodo } from '@/utils/periodos.js'
import '@/components/panel/PanelBloques.css'
import '@/components/panel/PanelFiltros.css'
import '@/components/reports/Informes.css'

const VALOR_GRAFICO = {
  vendidos: { campo: 'units_sold', formato: (v) => `${v} u.` },
  ingreso: { campo: 'revenue', formato: formatearPrecio },
  ganancia: { campo: 'gross_profit', formato: formatearPrecio },
}

export default function ProductReportPage() {
  const { esAdmin, preset, periodo, vendedorId, categoriaId, hoy, cambiar, params } = useFiltrosInforme()
  const { activas } = useCategorias()
  const vista = VISTAS_PRODUCTOS[params.get('vista')] ? params.get('vista') : 'vendidos'
  const [verTodos, setVerTodos] = useState(false)
  const { desde, hasta } = periodo

  const datos = useDatos(
    useCallback(() => getProductos({ desde, hasta, vendedorId, categoriaId }), [desde, hasta, vendedorId, categoriaId]),
    [desde, hasta, vendedorId, categoriaId],
  )
  const lista = datos.datos ? filtrarProductos(datos.datos, vista) : []
  const visibles = verTodos ? lista : lista.slice(0, 20)
  const grafico = VALOR_GRAFICO[vista]

  const columnas = [
    { clave: 'product_name', titulo: 'Producto', principal: true },
    ...(esAdmin && !vendedorId ? [{ clave: 'seller_name', titulo: 'Vendedor', ocultarEnMovil: true }] : []),
    { clave: 'category_name', titulo: 'Categoría', ocultarEnMovil: true, render: (p) => p.category_name ?? '—' },
    { clave: 'units_sold', titulo: 'Vendidas', alinear: 'derecha' },
    { clave: 'revenue', titulo: 'Ingreso neto', alinear: 'derecha', render: (p) => formatearPrecio(p.revenue) },
    { clave: 'gross_profit', titulo: 'Ganancia', alinear: 'derecha', render: (p) => formatearPrecio(p.gross_profit) },
    {
      clave: 'stock',
      titulo: 'Stock hoy',
      alinear: 'derecha',
      render: (p) => (
        <span className={p.stock === 0 ? 'texto-error' : p.stock <= p.minimum_stock ? 'texto-aviso' : undefined}>
          {p.stock}
        </span>
      ),
    },
    {
      clave: 'last_sale_date',
      titulo: 'Última venta',
      ocultarEnMovil: true,
      render: (p) => (p.last_sale_date ? formatearFecha(p.last_sale_date) : 'Nunca'),
    },
  ]

  const exportar = () =>
    descargarCsv(
      nombreArchivo('productos', periodo, VISTAS_PRODUCTOS[vista].texto),
      [
        { titulo: 'Producto', valor: (p) => p.product_name },
        ...(esAdmin ? [{ titulo: 'Vendedor', valor: (p) => p.seller_name }] : []),
        { titulo: 'Categoría', valor: (p) => p.category_name ?? '' },
        { titulo: 'Activo', valor: (p) => (p.active ? 'Sí' : 'No') },
        { titulo: 'Unidades vendidas', valor: (p) => p.units_sold },
        { titulo: 'Ventas (número)', valor: (p) => p.sales_count },
        { titulo: 'Ingreso neto', valor: (p) => p.revenue },
        { titulo: 'Costo de ventas', valor: (p) => p.cost_of_sales },
        { titulo: 'Ganancia bruta', valor: (p) => p.gross_profit },
        { titulo: 'Stock actual', valor: (p) => p.stock },
        { titulo: 'Stock mínimo', valor: (p) => p.minimum_stock },
        { titulo: 'Costo unitario actual', valor: (p) => p.cost_price },
        { titulo: 'Precio actual', valor: (p) => p.sale_price },
        { titulo: 'Última venta', valor: (p) => p.last_sale_date ?? '' },
      ],
      lista,
    )

  return (
    <section>
      <PageHeader
        titulo="Análisis de productos"
        descripcion={`${textoPeriodo(periodo)} · ${VISTAS_PRODUCTOS[vista].texto}`}
        acciones={
          <div className="acciones-informe no-imprimir">
            <Button variante="contorno" tamano="sm" icono={Download} onClick={exportar} disabled={!lista.length}>
              Exportar CSV
            </Button>
            <Button variante="contorno" tamano="sm" icono={Printer} onClick={() => window.print()}>
              Imprimir
            </Button>
          </div>
        }
      />
      <ReportsNav esAdmin={esAdmin} />

      <div className="barra-filtros no-imprimir">
        <PeriodFilter preset={preset} periodo={periodo} hoy={hoy} onCambiar={cambiar} />
        <SelectFilter
          etiqueta="Categoría"
          valor={categoriaId}
          opciones={[{ valor: '', texto: 'Todas' }, ...(activas ?? []).map((c) => ({ valor: c.id, texto: c.name }))]}
          onCambiar={(v) => cambiar({ categoria: v })}
        />
        {esAdmin && <SellerFilter valor={vendedorId} onCambiar={(v) => cambiar({ vendedor: v })} />}
      </div>

      <div className="vistas-productos no-imprimir" role="group" aria-label="Tipo de análisis">
        {Object.entries(VISTAS_PRODUCTOS).map(([clave, v]) => (
          <button
            key={clave}
            type="button"
            aria-pressed={vista === clave}
            onClick={() => {
              setVerTodos(false)
              cambiar({ vista: clave === 'vendidos' ? '' : clave })
            }}
          >
            {v.texto}
          </button>
        ))}
      </div>
      <p className="texto-tenue" style={{ marginTop: 0 }}>
        {VISTAS_PRODUCTOS[vista].ayuda}
      </p>

      {datos.error ? (
        <ErrorState onReintentar={datos.recargar} titulo="No se pudo cargar el análisis" />
      ) : datos.datos === undefined ? (
        <LoadingState texto="Analizando productos…" />
      ) : (
        <>
          {grafico && lista.length > 0 && (
            <div className="bloque" style={{ marginBottom: 'var(--espacio-4)' }}>
              <HBarChart
                titulo={`Top ${Math.min(10, lista.length)}: ${VISTAS_PRODUCTOS[vista].texto.toLowerCase()}`}
                filas={lista.slice(0, 10).map((p) => ({
                  id: p.product_id,
                  etiqueta: p.product_name,
                  valor: p[grafico.campo],
                  nota: esAdmin && !vendedorId ? p.seller_name : undefined,
                }))}
                formato={grafico.formato}
              />
            </div>
          )}
          <DataTable
            titulo={VISTAS_PRODUCTOS[vista].texto}
            filas={visibles}
            claveFila={(p) => p.product_id}
            columnas={columnas}
            vacio={
              <EmptyState icono={PackageSearch} titulo="No hay productos en esta lista">
                {vista === 'vendidos' || vista === 'ingreso' || vista === 'ganancia'
                  ? 'No hubo ventas en este periodo con los filtros elegidos.'
                  : '¡Bien! Ningún producto cumple esta condición.'}
              </EmptyState>
            }
          />
          {lista.length > visibles.length && (
            <div style={{ marginTop: 'var(--espacio-3)' }} className="no-imprimir">
              <Button variante="fantasma" tamano="sm" onClick={() => setVerTodos(true)}>
                Ver los {lista.length} productos
              </Button>
            </div>
          )}
        </>
      )}
    </section>
  )
}
