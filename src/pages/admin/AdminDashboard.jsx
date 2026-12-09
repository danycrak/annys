import { useCallback, useMemo } from 'react'
import { Boxes, ChartColumn, PackageSearch, Receipt, Sparkles, Users, Wallet } from 'lucide-react'
import ActivityList from '@/components/panel/ActivityList.jsx'
import LowStockList from '@/components/panel/LowStockList.jsx'
import QuickLinks from '@/components/panel/QuickLinks.jsx'
import { tarjetasResumen } from '@/components/panel/indicadores.js'
import DataTable from '@/components/ui/DataTable.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import StatCard from '@/components/ui/StatCard.jsx'
import { ErrorState, Skeleton } from '@/components/ui/States.jsx'
import Button from '@/components/ui/Button.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { useDatos } from '@/hooks/useDatos.js'
import { getActividadReciente, getResumenMes, listSellers } from '@/services/panelService.js'
import { formatearMes, mesActual } from '@/utils/fechas.js'
import { formatearPrecio } from '@/utils/format.js'
import { consultaInformeMes } from '@/utils/periodos.js'
import { PATHS } from '@/routes/paths.js'
import '@/components/panel/PanelBloques.css'
import '@/components/ui/StatCard.css'

const ACCESOS = [
  { to: PATHS.informes, icono: ChartColumn, titulo: 'Informes', detalle: 'Resultados, productos, vendedores y cierres' },
  { to: PATHS.productos, icono: Boxes, titulo: 'Productos', detalle: 'Catálogo de todos los vendedores' },
  { to: PATHS.inventario, icono: PackageSearch, titulo: 'Inventario', detalle: 'Existencias y movimientos' },
  { to: PATHS.ventas, icono: Receipt, titulo: 'Ventas', detalle: 'Todas las ventas del mes' },
  { to: PATHS.gastos, icono: Wallet, titulo: 'Gastos', detalle: 'Gastos por vendedor' },
  { to: PATHS.equipo, icono: Users, titulo: 'Equipo', detalle: 'Vendedores y su estado' },
]

const dinero = (v) => formatearPrecio(v)

export default function AdminDashboard() {
  const { profile } = useAuth()
  const periodo = mesActual()

  const resumen = useDatos(
    useCallback(() => Promise.all([getResumenMes({ ...periodo, desglose: true }), listSellers()]), [periodo.anio, periodo.mes]), // eslint-disable-line react-hooks/exhaustive-deps
    [periodo.anio, periodo.mes],
  )
  const actividad = useDatos(useCallback(() => getActividadReciente({ limite: 8 }), []), [])

  const [datos, vendedores] = resumen.datos ?? []
  const nombres = useMemo(() => new Map((vendedores ?? []).map((v) => [v.id, v.full_name])), [vendedores])

  const filasComparacion = (vendedores ?? [])
    .filter((v) => {
      const d = datos?.porVendedor.get(v.id)
      return v.active || Boolean(d && (d.numVentas || d.gastos || d.productos))
    })
    .map((v) => ({ id: v.id, nombre: v.full_name, activo: v.active, ...(datos?.porVendedor.get(v.id) ?? null) }))

  return (
    <section>
      <PageHeader
        titulo="Panel administrativo"
        descripcion={`Hola, ${profile.full_name}. Así va ANNYS en ${formatearMes(periodo)}.`}
        acciones={
          <Button to={`${PATHS.informes}${consultaInformeMes(periodo)}`} variante="contorno" tamano="sm" icono={ChartColumn}>
            Ver informe del mes
          </Button>
        }
      />

      {resumen.error ? (
        <ErrorState onReintentar={resumen.recargar} titulo="No se pudo cargar el resumen" />
      ) : (
        <>
          <div className="indicadores">
            {tarjetasResumen(datos?.total).map((t) => (
              <StatCard key={t.titulo} {...t} />
            ))}
          </div>

          <div className="bloque" style={{ marginBottom: 'var(--espacio-6)' }}>
            <div className="bloque__cabecera">
              <h2>Comparación por vendedor</h2>
              <p className="texto-tenue">Cifras del mes, separadas por vendedor.</p>
            </div>
            {!datos ? (
              <Skeleton alto="140px" />
            ) : (
              <DataTable
                titulo="Comparación por vendedor"
                filas={filasComparacion}
                columnas={[
                  { clave: 'nombre', titulo: 'Vendedor', principal: true },
                  { clave: 'ventas', titulo: 'Ventas', alinear: 'derecha', render: (f) => dinero(f.ventas ?? 0) },
                  { clave: 'numVentas', titulo: 'N.º ventas', alinear: 'derecha', render: (f) => f.numVentas ?? 0 },
                  { clave: 'gananciaBruta', titulo: 'Ganancia bruta', alinear: 'derecha', render: (f) => dinero(f.gananciaBruta ?? 0) },
                  { clave: 'gastos', titulo: 'Gastos', alinear: 'derecha', render: (f) => dinero(f.gastos ?? 0) },
                  {
                    clave: 'gananciaNeta',
                    titulo: 'Ganancia neta',
                    alinear: 'derecha',
                    render: (f) => (
                      <strong className={(f.gananciaNeta ?? 0) < 0 ? 'texto-error' : undefined}>
                        {dinero(f.gananciaNeta ?? 0)}
                      </strong>
                    ),
                  },
                  { clave: 'porCobrar', titulo: 'Por cobrar', alinear: 'derecha', render: (f) => dinero(f.porCobrar ?? 0) },
                  { clave: 'productosActivos', titulo: 'Productos activos', alinear: 'derecha', render: (f) => f.productosActivos ?? 0 },
                  {
                    clave: 'stockBajo',
                    titulo: 'Stock bajo',
                    alinear: 'derecha',
                    render: (f) => {
                      const n = f.stockBajo?.length ?? 0
                      return <span className={n ? 'texto-aviso' : undefined}>{n}</span>
                    },
                  },
                ]}
              />
            )}
          </div>

          <div className="bloques bloques--2">
            <div className="bloque">
              <div className="bloque__cabecera">
                <h2>Stock bajo</h2>
              </div>
              {datos ? <LowStockList productos={datos.total.stockBajo} nombresVendedor={nombres} /> : <Skeleton alto="120px" />}
            </div>
            <div className="bloque">
              <div className="bloque__cabecera">
                <h2>Actividad reciente</h2>
              </div>
              <ActivityList
                eventos={actividad.datos}
                error={actividad.error}
                onReintentar={actividad.recargar}
                mostrarVendedor
              />
            </div>
          </div>
        </>
      )}

      <div className="bloque bloque--sin-marco" style={{ marginBottom: 'var(--espacio-5)' }}>
        <div className="bloque__cabecera">
          <h2>Accesos rápidos</h2>
        </div>
        <QuickLinks enlaces={ACCESOS} />
      </div>

      <div className="tarjeta-info">
        <span className="tarjeta-info__icono" aria-hidden="true">
          <Sparkles size={20} />
        </span>
        <div>
          <strong>ANNYS AI</strong>
          <p>Recomendaciones automáticas sobre ventas e inventario. Disponible en una fase posterior.</p>
        </div>
      </div>
    </section>
  )
}
