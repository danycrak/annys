import { useCallback, useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { ArrowLeft } from 'lucide-react'
import SaleForm from '@/components/sales/SaleForm.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import { ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { useDatos } from '@/hooks/useDatos.js'
import { useToast } from '@/hooks/useToast.js'
import { PATHS, rutaVenta } from '@/routes/paths.js'
import { createSale, listProductosVendibles, mensajeErrorVenta } from '@/services/salesService.js'
import { formatearPrecio } from '@/utils/format.js'
import '@/components/sales/Ventas.css'

/** /panel/ventas/nueva: registrar una venta propia (también Daniel, con sus productos). */
export default function NewSalePage() {
  const { user } = useAuth()
  const { avisar } = useToast()
  const navigate = useNavigate()
  const [error, setError] = useState(null)
  const productos = useDatos(
    useCallback(() => listProductosVendibles(user.id), [user.id]),
    [user.id],
  )

  const guardar = async (datos) => {
    setError(null)
    try {
      const r = await createSale(datos)
      avisar(
        r.duplicated
          ? `La venta ${r.sale_number} ya estaba registrada.`
          : `Venta ${r.sale_number} registrada por ${formatearPrecio(r.total)}.`,
        'exito',
      )
      navigate(rutaVenta(r.sale_id), { replace: true })
    } catch (e) {
      console.error(e)
      setError(mensajeErrorVenta(e))
      productos.recargar()
      window.scrollTo({ top: 0, behavior: 'smooth' })
      throw e
    }
  }

  return (
    <section>
      <Link to={PATHS.ventas} className="volver-ventas">
        <ArrowLeft size={18} aria-hidden="true" /> Ventas
      </Link>
      <PageHeader
        titulo="Nueva venta"
        descripcion="Registra solo ventas confirmadas. El stock se descuenta al guardar y los importes los calcula el sistema."
      />
      {productos.error ? (
        <ErrorState onReintentar={productos.recargar} />
      ) : productos.datos === undefined ? (
        <LoadingState texto="Cargando tus productos…" />
      ) : (
        <SaleForm
          productos={productos.datos}
          errorServidor={error}
          onGuardar={guardar}
          onCancelar={() => navigate(PATHS.ventas)}
        />
      )}
    </section>
  )
}
