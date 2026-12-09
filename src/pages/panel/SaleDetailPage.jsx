import { useCallback, useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import { ArrowLeft, SearchX } from 'lucide-react'
import PaymentForm from '@/components/sales/PaymentForm.jsx'
import SaleCancellationDialog from '@/components/sales/SaleCancellationDialog.jsx'
import SaleDetail from '@/components/sales/SaleDetail.jsx'
import Alert from '@/components/ui/Alert.jsx'
import ConfirmDialog from '@/components/ui/ConfirmDialog.jsx'
import FormField from '@/components/ui/FormField.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useDatos } from '@/hooks/useDatos.js'
import { useToast } from '@/hooks/useToast.js'
import { PATHS } from '@/routes/paths.js'
import { getSale, mensajeErrorVenta, voidPayment } from '@/services/salesService.js'
import { formatearPrecio } from '@/utils/format.js'
import '@/components/sales/Ventas.css'

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

/** /panel/ventas/:id: detalle de la venta con pagos, devoluciones y anulación. */
export default function SaleDetailPage() {
  const { id } = useParams()
  const { avisar } = useToast()
  const valido = UUID.test(id ?? '')
  const venta = useDatos(
    useCallback(() => (valido ? getSale(id) : Promise.resolve(null)), [id, valido]),
    [id],
    { conservar: true },
  )
  const [dialogo, setDialogo] = useState(null) // 'pago' | 'devolucion' | 'anulacion'
  const [pagoAnular, setPagoAnular] = useState(null)
  const [motivo, setMotivo] = useState('')
  const [errorAnular, setErrorAnular] = useState(null)
  const [anulandoPago, setAnulandoPago] = useState(false)

  const v = venta.datos

  const anularPago = async () => {
    if (motivo.trim().length < 3) {
      setErrorAnular('Indica el motivo (al menos 3 caracteres).')
      return
    }
    setAnulandoPago(true)
    try {
      await voidPayment({ pagoId: pagoAnular.id, motivo })
      avisar('Pago anulado. El saldo se recalculó.', 'exito')
      setPagoAnular(null)
      venta.recargar()
    } catch (e) {
      console.error(e)
      setErrorAnular(mensajeErrorVenta(e))
    } finally {
      setAnulandoPago(false)
    }
  }

  return (
    <section>
      <Link to={PATHS.ventas} className="volver-ventas">
        <ArrowLeft size={18} aria-hidden="true" /> Ventas
      </Link>
      {venta.error ? (
        <ErrorState onReintentar={venta.recargar} />
      ) : v === undefined ? (
        <LoadingState texto="Cargando la venta…" />
      ) : v === null ? (
        <EmptyState icono={SearchX} titulo="Venta no encontrada">
          No existe o no tienes permiso para verla.
        </EmptyState>
      ) : (
        <>
          <PageHeader titulo={`Venta ${v.sale_number ?? ''}`.trim()} descripcion={`Total neto ${formatearPrecio(v.net_total)}`} />
          <SaleDetail
            venta={v}
            onPagar={() => setDialogo('pago')}
            onDevolver={() => setDialogo('devolucion')}
            onAnular={() => setDialogo('anulacion')}
            onAnularPago={(p) => {
              setPagoAnular(p)
              setMotivo('')
              setErrorAnular(null)
            }}
          />

          {dialogo === 'pago' && (
            <PaymentForm
              venta={v}
              onCerrar={() => setDialogo(null)}
              onHecho={() => {
                setDialogo(null)
                avisar('Pago registrado.', 'exito')
                venta.recargar()
              }}
            />
          )}
          {(dialogo === 'devolucion' || dialogo === 'anulacion') && (
            <SaleCancellationDialog
              venta={v}
              modo={dialogo}
              onCerrar={() => setDialogo(null)}
              onHecho={(r) => {
                setDialogo(null)
                avisar(
                  (dialogo === 'anulacion' ? 'Venta anulada. ' : 'Devolución registrada. ') +
                    (r?.refund_amount > 0 ? `Reembolso registrado: ${formatearPrecio(r.refund_amount)}.` : 'El stock se repuso.'),
                  'exito',
                )
                venta.recargar()
              }}
            />
          )}
          <ConfirmDialog
            abierto={Boolean(pagoAnular)}
            titulo="¿Anular este pago?"
            textoConfirmar="Anular pago"
            peligro
            procesando={anulandoPago}
            onConfirmar={anularPago}
            onCancelar={() => setPagoAnular(null)}
          >
            {pagoAnular && (
              <>
                <p>
                  Pago de <strong>{formatearPrecio(pagoAnular.amount)}</strong>. Quedará en el historial marcado como anulado y
                  el saldo volverá a subir.
                </p>
                {errorAnular && <Alert tipo="error">{errorAnular}</Alert>}
                <FormField
                  as="textarea"
                  rows={2}
                  etiqueta="Motivo (obligatorio)"
                  maxLength={300}
                  value={motivo}
                  onChange={(e) => {
                    setMotivo(e.target.value)
                    setErrorAnular(null)
                  }}
                  disabled={anulandoPago}
                />
              </>
            )}
          </ConfirmDialog>
        </>
      )}
    </section>
  )
}
