import { useCallback } from 'react'
import { Boxes, ChartColumn, PackageSearch, Receipt, Wallet } from 'lucide-react'
import ActivityList from '@/components/panel/ActivityList.jsx'
import LowStockList from '@/components/panel/LowStockList.jsx'
import QuickLinks from '@/components/panel/QuickLinks.jsx'
import { tarjetasResumen } from '@/components/panel/indicadores.js'
import Alert from '@/components/ui/Alert.jsx'
import Button from '@/components/ui/Button.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import StatCard from '@/components/ui/StatCard.jsx'
import { ErrorState, Skeleton } from '@/components/ui/States.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { useDatos } from '@/hooks/useDatos.js'
import { getActividadReciente, getResumenMes } from '@/services/panelService.js'
import { formatearMes, mesActual } from '@/utils/fechas.js'
import { formatearPrecio } from '@/utils/format.js'
import { PATHS } from '@/routes/paths.js'
import '@/components/panel/PanelBloques.css'
import '@/components/ui/StatCard.css'
import { normalizarWhatsApp } from '@/utils/whatsapp.js'

const ACCESOS = [
  { to: PATHS.productos, icono: Boxes, titulo: 'Mis productos', detalle: 'Precios, costos y estado' },
  { to: PATHS.inventario, icono: PackageSearch, titulo: 'Inventario', detalle: 'Existencias y movimientos' },
  { to: PATHS.nuevaVenta, icono: Receipt, titulo: 'Nueva venta', detalle: 'Registrar una venta confirmada' },
  { to: PATHS.ventas, icono: Receipt, titulo: 'Ventas', detalle: 'Historial, pagos y devoluciones' },
  { to: PATHS.gastos, icono: Wallet, titulo: 'Gastos', detalle: 'Mis gastos del mes' },
  { to: PATHS.informes, icono: ChartColumn, titulo: 'Informes', detalle: 'Mis resultados por mes' },
]

/**
 * Avisos calculados a partir de datos reales (no hay tabla de notificaciones):
 * WhatsApp sin configurar, sin productos, stock bajo y ventas por cobrar.
 */
function avisos({ profile, r }) {
  const lista = []
  if (!normalizarWhatsApp(profile.whatsapp_number)) {
    lista.push({
      tipo: 'error',
      titulo: profile.whatsapp_number ? 'Tu número de WhatsApp no es válido' : 'Falta tu número de WhatsApp',
      texto: 'Sin él, los clientes no pueden escribirte desde el catálogo.',
      accion: { to: PATHS.perfil, texto: 'Agregar en Mi perfil' },
    })
  }
  if (r.productos === 0) {
    lista.push({ tipo: 'info', titulo: 'Aún no tienes productos registrados', texto: 'Créalos desde «Mis productos».', accion: { to: PATHS.nuevoProducto, texto: 'Nuevo producto' } })
  }
  if (r.stockBajo.length) {
    lista.push({
      tipo: 'aviso',
      titulo: `${r.stockBajo.length} ${r.stockBajo.length === 1 ? 'producto' : 'productos'} con stock bajo`,
      texto: 'Revisa tus existencias para no quedarte sin productos.',
      accion: { to: `${PATHS.productos}?estado=stock-bajo`, texto: 'Ver productos' },
    })
  }
  if (r.porCobrar > 0) {
    lista.push({
      tipo: 'aviso',
      titulo: `${formatearPrecio(r.porCobrar)} por cobrar este mes`,
      texto: 'Tienes ventas con pago pendiente o parcial.',
      accion: { to: `${PATHS.ventas}?estado=saldo`, texto: 'Ver ventas por cobrar' },
    })
  }
  return lista
}

export default function SellerDashboard() {
  const { profile, role } = useAuth()
  const periodo = mesActual()
  const sellerId = profile.id

  // Se filtra por el propio usuario; para un vendedor RLS ya lo impone igualmente.
  const resumen = useDatos(
    useCallback(() => getResumenMes({ vendedorId: sellerId, ...periodo }), [sellerId, periodo.anio, periodo.mes]), // eslint-disable-line react-hooks/exhaustive-deps
    [sellerId, periodo.anio, periodo.mes],
  )
  const actividad = useDatos(
    useCallback(() => getActividadReciente({ vendedorId: sellerId, limite: 6 }), [sellerId]),
    [sellerId],
  )
  const r = resumen.datos?.total

  return (
    <section>
      <PageHeader
        titulo={role === 'admin' ? 'Mi tienda' : 'Mi panel'}
        descripcion={`Hola, ${profile.full_name}. Tus resultados de ${formatearMes(periodo)}; solo ves tus propios datos.`}
      />

      {r && avisos({ profile, r }).length > 0 && (
        <div className="avisos" aria-label="Avisos">
          {avisos({ profile, r }).map((a) => (
            <Alert
              key={a.titulo}
              tipo={a.tipo}
              titulo={a.titulo}
              accion={
                a.accion && (
                  <Button to={a.accion.to} variante="contorno" tamano="sm">
                    {a.accion.texto}
                  </Button>
                )
              }
            >
              {a.texto}
            </Alert>
          ))}
        </div>
      )}

      {resumen.error ? (
        <ErrorState onReintentar={resumen.recargar} titulo="No se pudo cargar tu resumen" />
      ) : (
        <div className="indicadores">
          {tarjetasResumen(r).map((t) => (
            <StatCard key={t.titulo} {...t} />
          ))}
        </div>
      )}

      <div className="bloques bloques--2">
        <div className="bloque">
          <div className="bloque__cabecera">
            <h2>Mis últimas ventas y movimientos</h2>
          </div>
          <ActivityList eventos={actividad.datos} error={actividad.error} onReintentar={actividad.recargar} />
        </div>
        <div className="bloque">
          <div className="bloque__cabecera">
            <h2>Stock bajo</h2>
          </div>
          {r ? <LowStockList productos={r.stockBajo} /> : <Skeleton alto="120px" />}
        </div>
      </div>

      <div className="bloque bloque--sin-marco">
        <div className="bloque__cabecera">
          <h2>Accesos rápidos</h2>
        </div>
        <QuickLinks enlaces={ACCESOS} />
      </div>
    </section>
  )
}
