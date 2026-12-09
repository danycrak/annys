import { History } from 'lucide-react'
import Badge from '@/components/ui/Badge.jsx'
import DataTable from '@/components/ui/DataTable.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { TIPOS_MOVIMIENTO } from '@/services/inventoryService.js'
import { formatearFechaHora } from '@/utils/fechas.js'

/**
 * Historial de inventario (solo lectura). movimientos: resultado de useDatos(listMovimientos).
 * conProducto / conVendedor: columnas extra para el historial global.
 */
export default function InventoryHistory({ movimientos, conProducto = false, conVendedor = false, vacio }) {
  if (movimientos.error) return <ErrorState compacto onReintentar={movimientos.recargar} titulo="No se pudo cargar el historial" />
  if (movimientos.datos === undefined) return <LoadingState texto="Cargando historial…" />

  const columnas = [
    { clave: 'fecha', titulo: 'Fecha', render: (m) => formatearFechaHora(m.fecha), ...(conProducto ? {} : { principal: true }) },
    ...(conProducto ? [{ clave: 'producto', titulo: 'Producto', principal: true }] : []),
    ...(conVendedor ? [{ clave: 'vendedor', titulo: 'Vendedor', ocultarEnMovil: true }] : []),
    {
      clave: 'tipo',
      titulo: 'Tipo',
      render: (m) => <Badge tono={TIPOS_MOVIMIENTO[m.tipo]?.tono ?? 'neutro'}>{TIPOS_MOVIMIENTO[m.tipo]?.texto ?? m.tipo}</Badge>,
    },
    {
      clave: 'cambio',
      titulo: 'Cantidad',
      alinear: 'derecha',
      render: (m) => (
        <span className={m.cambio > 0 ? 'texto-exito' : m.cambio < 0 ? 'texto-error' : undefined}>
          {m.cambio > 0 ? `+${m.cambio}` : m.cambio}
        </span>
      ),
    },
    { clave: 'anterior', titulo: 'Stock anterior', alinear: 'derecha' },
    { clave: 'resultante', titulo: 'Stock resultante', alinear: 'derecha' },
    { clave: 'responsable', titulo: 'Responsable' },
    { clave: 'motivo', titulo: 'Motivo', render: (m) => m.motivo || <span className="texto-tenue">—</span> },
  ]

  return (
    <div className="historial-inventario">
      <DataTable
        titulo="Historial de inventario"
        columnas={columnas}
        filas={movimientos.datos}
        vacio={vacio ?? <EmptyState compacto icono={History} titulo="Todavía no hay movimientos" />}
      />
    </div>
  )
}
