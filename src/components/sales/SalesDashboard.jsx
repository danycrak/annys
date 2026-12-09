import { useCallback, useMemo } from 'react'
import { HandCoins, Plus, Receipt, SearchX, Undo2, Wallet } from 'lucide-react'
import Alert from '@/components/ui/Alert.jsx'
import Button from '@/components/ui/Button.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import StatCard from '@/components/ui/StatCard.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useDatos } from '@/hooks/useDatos.js'
import { useFiltrosPanel } from '@/hooks/useFiltrosPanel.js'
import { PATHS } from '@/routes/paths.js'
import { ESTADOS_PAGO, FILTRO_ESTADO, hoyEcuador, listSales } from '@/services/salesService.js'
import { formatearFecha } from '@/utils/fechas.js'
import { formatearPrecio } from '@/utils/format.js'
import SalesFilters from './SalesFilters.jsx'
import SalesTable from './SalesTable.jsx'
import '@/components/ui/StatCard.css'
import './Ventas.css'

const FECHA = /^\d{4}-\d{2}-\d{2}$/

/**
 * Ventas: indicadores del periodo + historial filtrable. Cada vendedor ve solo lo suyo (RLS);
 * el admin ve todo y puede filtrar por vendedor. Por defecto, el mes en curso.
 */
export default function SalesDashboard() {
  const { esAdmin, vendedorId, params, cambiar } = useFiltrosPanel()
  const hoy = hoyEcuador()
  const inicioMes = `${hoy.slice(0, 8)}01`
  const desde = FECHA.test(params.get('desde') ?? '') ? params.get('desde') : inicioMes
  const hasta = FECHA.test(params.get('hasta') ?? '') ? params.get('hasta') : hoy
  const estado = FILTRO_ESTADO[params.get('estado')] ? params.get('estado') : ''
  const q = (params.get('q') ?? '').slice(0, 60)
  const filtros = { desde, hasta, estado, q, vendedor: vendedorId }
  const hayFiltros = Boolean(params.get('desde') || params.get('hasta') || estado || q || vendedorId)

  const hastaReal = hasta < desde ? desde : hasta
  const estadoPago = ESTADOS_PAGO[estado] || estado === 'saldo' ? estado : undefined
  const estadoVenta = estado === 'returned' || estado === 'cancelled' ? estado : undefined
  const ventas = useDatos(
    useCallback(
      () => listSales({ desde, hasta: hastaReal, vendedorId, estadoPago, estadoVenta, busqueda: q }),
      [desde, hastaReal, vendedorId, estadoPago, estadoVenta, q],
    ),
    [desde, hastaReal, vendedorId, estadoPago, estadoVenta, q],
  )

  const resumen = useMemo(() => {
    if (!ventas.datos) return null
    const vigentes = ventas.datos.filter((v) => v.sale_status === 'completed')
    return {
      n: vigentes.length,
      total: vigentes.reduce((t, v) => t + v.net_total, 0),
      cobrado: vigentes.reduce((t, v) => t + v.amount_paid, 0),
      porCobrar: vigentes.reduce((t, v) => t + v.balance, 0),
      pendientes: vigentes.filter((v) => v.balance > 0).length,
      anuladas: ventas.datos.length - vigentes.length,
    }
  }, [ventas.datos])

  const periodo = desde === hasta ? formatearFecha(desde) : `${formatearFecha(desde)} al ${formatearFecha(hasta)}`

  return (
    <section>
      <PageHeader
        titulo="Ventas"
        descripcion={`Ventas registradas del ${periodo}.`}
        acciones={
          <Button icono={Plus} to={PATHS.nuevaVenta}>
            Nueva venta
          </Button>
        }
      />

      <div style={{ marginBottom: 'var(--espacio-4)' }}>
        <Alert tipo="info">
          Una consulta por WhatsApp no es una venta: registra aquí solo las ventas confirmadas. Al registrarla, el stock se
          descuenta solo.
        </Alert>
      </div>

      <SalesFilters
        filtros={filtros}
        esAdmin={esAdmin}
        hoy={hoy}
        onCambiar={cambiar}
        hayFiltros={hayFiltros}
        onLimpiar={() => cambiar({ desde: '', hasta: '', estado: '', q: '', vendedor: '' })}
      />

      {ventas.error ? (
        <ErrorState onReintentar={ventas.recargar} />
      ) : ventas.datos === undefined ? (
        <LoadingState texto="Cargando ventas…" />
      ) : (
        <>
          <div className="indicadores">
            <StatCard icono={Receipt} titulo="Total vendido" valor={formatearPrecio(resumen.total)} nota={`${resumen.n} vigentes`} />
            <StatCard icono={Wallet} titulo="Cobrado" valor={formatearPrecio(resumen.cobrado)} />
            <StatCard
              icono={HandCoins}
              titulo="Por cobrar"
              valor={formatearPrecio(resumen.porCobrar)}
              nota={resumen.pendientes ? `${resumen.pendientes} con saldo` : 'Todo cobrado'}
              tono={resumen.porCobrar > 0 ? 'aviso' : 'normal'}
            />
            <StatCard icono={Undo2} titulo="Devueltas o anuladas" valor={String(resumen.anuladas)} />
          </div>

          <SalesTable
            ventas={ventas.datos}
            mostrarVendedor={esAdmin && !vendedorId}
            vacio={
              hayFiltros ? (
                <EmptyState icono={SearchX} titulo="No hay ventas con esos filtros">
                  Prueba con otro periodo o limpia los filtros.
                </EmptyState>
              ) : (
                <EmptyState icono={Receipt} titulo="Aún no hay ventas este mes">
                  Registra la primera con «Nueva venta».
                </EmptyState>
              )
            }
          />
          {ventas.datos.length === 500 && (
            <p className="texto-tenue" style={{ fontSize: 'var(--texto-sm)' }}>
              Se muestran las 500 ventas más recientes del periodo. Acorta el periodo para ver el resto.
            </p>
          )}
        </>
      )}
    </section>
  )
}
