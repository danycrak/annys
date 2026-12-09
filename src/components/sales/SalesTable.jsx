import { Link } from 'react-router-dom'
import DataTable from '@/components/ui/DataTable.jsx'
import { rutaVenta } from '@/routes/paths.js'
import { formatearFechaHora } from '@/utils/fechas.js'
import { formatearPrecio } from '@/utils/format.js'
import PaymentStatusBadge from './PaymentStatusBadge.jsx'

/** Historial de ventas. Cada número abre el detalle. */
export default function SalesTable({ ventas, mostrarVendedor, vacio }) {
  return (
    <DataTable
      titulo="Historial de ventas"
      filas={ventas}
      vacio={vacio}
      columnas={[
        {
          clave: 'sale_number',
          titulo: 'Venta',
          principal: true,
          render: (v) => (
            <Link to={rutaVenta(v.id)} className="enlace-venta">
              {v.sale_number ?? 'Sin número'}
            </Link>
          ),
        },
        { clave: 'sale_date', titulo: 'Fecha', render: (v) => formatearFechaHora(v.sale_date) },
        { clave: 'customer_name', titulo: 'Cliente', render: (v) => v.customer_name || '—', ocultarEnMovil: true },
        ...(mostrarVendedor ? [{ clave: 'seller_name', titulo: 'Vendedor', render: (v) => v.seller_name ?? '—' }] : []),
        {
          clave: 'units',
          titulo: 'Unid.',
          alinear: 'derecha',
          render: (v) => (v.returned_units ? `${v.units - v.returned_units} de ${v.units}` : v.units),
        },
        { clave: 'net_total', titulo: 'Total', alinear: 'derecha', render: (v) => formatearPrecio(v.net_total) },
        { clave: 'amount_paid', titulo: 'Pagado', alinear: 'derecha', render: (v) => formatearPrecio(v.amount_paid) },
        {
          clave: 'balance',
          titulo: 'Saldo',
          alinear: 'derecha',
          render: (v) => (v.balance > 0 ? <strong>{formatearPrecio(v.balance)}</strong> : formatearPrecio(0)),
        },
        { clave: 'estado', titulo: 'Estado', render: (v) => <PaymentStatusBadge venta={v} /> },
      ]}
    />
  )
}
