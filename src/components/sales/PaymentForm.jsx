import { useState } from 'react'
import { Save } from 'lucide-react'
import Alert from '@/components/ui/Alert.jsx'
import Button from '@/components/ui/Button.jsx'
import FormField from '@/components/ui/FormField.jsx'
import Modal from '@/components/ui/Modal.jsx'
import {
  METODOS_PAGO,
  hoyEcuador,
  mensajeErrorVenta,
  nuevoIdPeticion,
  registerPayment,
} from '@/services/salesService.js'
import { formatearPrecio } from '@/utils/format.js'

const IMPORTE = /^\d+(\.\d{1,2})?$/

/**
 * Registrar un abono. No se puede cobrar más que el saldo (la base lo impide también).
 * venta: { id, sale_number, balance, sale_date }. onHecho() tras guardar.
 */
export default function PaymentForm({ venta, onCerrar, onHecho }) {
  const hoy = hoyEcuador()
  const fechaVenta = new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Guayaquil' }).format(new Date(venta.sale_date))
  const [monto, setMonto] = useState('')
  const [fecha, setFecha] = useState(hoy)
  const [metodo, setMetodo] = useState('cash')
  const [referencia, setReferencia] = useState('')
  const [notas, setNotas] = useState('')
  const [errores, setErrores] = useState({})
  const [errorGeneral, setErrorGeneral] = useState(null)
  const [guardando, setGuardando] = useState(false)
  const [idPeticion] = useState(nuevoIdPeticion)

  const validar = () => {
    const e = {}
    const texto = monto.replace(',', '.').trim()
    const n = Number(texto)
    if (!IMPORTE.test(texto) || n <= 0) e.monto = 'Escribe un importe mayor que cero (hasta 2 decimales).'
    else if (n > venta.balance) e.monto = `No puede superar el saldo (${formatearPrecio(venta.balance)}).`
    if (!fecha) e.fecha = 'Indica la fecha del pago.'
    else if (fecha > hoy) e.fecha = 'La fecha no puede ser futura.'
    else if (fecha < fechaVenta) e.fecha = 'No puede ser anterior a la venta.'
    if (referencia.trim().length > 120) e.referencia = 'Máximo 120 caracteres.'
    if (notas.trim().length > 500) e.notas = 'Máximo 500 caracteres.'
    return e
  }

  const guardar = async (ev) => {
    ev.preventDefault()
    if (guardando) return
    const e = validar()
    setErrores(e)
    setErrorGeneral(null)
    if (Object.keys(e).length) return
    setGuardando(true)
    try {
      await registerPayment({
        ventaId: venta.id,
        monto: monto.replace(',', '.').trim(),
        fecha,
        metodo,
        referencia,
        notas,
        idPeticion,
      })
      onHecho()
    } catch (error) {
      console.error(error)
      setErrorGeneral(mensajeErrorVenta(error))
      setGuardando(false)
    }
  }

  return (
    <Modal
      abierto
      onCerrar={guardando ? undefined : onCerrar}
      titulo={`Registrar pago · ${venta.sale_number}`}
      pie={
        <>
          <Button variante="contorno" onClick={onCerrar} disabled={guardando}>
            Cancelar
          </Button>
          <Button type="submit" form="form-pago" icono={Save} cargando={guardando}>
            Registrar pago
          </Button>
        </>
      }
    >
      <form id="form-pago" className="form-modal-venta" onSubmit={guardar} noValidate>
        <p>
          Saldo pendiente: <strong className="cifra">{formatearPrecio(venta.balance)}</strong>
        </p>
        {errorGeneral && <Alert tipo="error">{errorGeneral}</Alert>}
        <fieldset disabled={guardando}>
          <div className="form-venta__fila">
            <FormField
              etiqueta="Monto"
              inputMode="decimal"
              placeholder="0.00"
              value={monto}
              onChange={(e) => {
                setMonto(e.target.value)
                setErrores((x) => ({ ...x, monto: undefined }))
              }}
              error={errores.monto}
            />
            <FormField
              etiqueta="Fecha del pago"
              type="date"
              min={fechaVenta}
              max={hoy}
              value={fecha}
              onChange={(e) => {
                setFecha(e.target.value)
                setErrores((x) => ({ ...x, fecha: undefined }))
              }}
              error={errores.fecha}
            />
          </div>
          <Button
            variante="fantasma"
            tamano="sm"
            onClick={() => {
              setMonto(venta.balance.toFixed(2))
              setErrores((x) => ({ ...x, monto: undefined }))
            }}
          >
            Pagar el saldo completo
          </Button>
          <div className="form-venta__fila">
            <FormField as="select" etiqueta="Método" value={metodo} onChange={(e) => setMetodo(e.target.value)}>
              {Object.entries(METODOS_PAGO).map(([valor, texto]) => (
                <option key={valor} value={valor}>
                  {texto}
                </option>
              ))}
            </FormField>
            <FormField
              etiqueta="Referencia (opcional)"
              ayuda="Nº de comprobante o de transferencia."
              maxLength={120}
              value={referencia}
              onChange={(e) => setReferencia(e.target.value)}
              error={errores.referencia}
            />
          </div>
          <FormField
            as="textarea"
            rows={2}
            etiqueta="Nota (opcional)"
            maxLength={500}
            value={notas}
            onChange={(e) => setNotas(e.target.value)}
            error={errores.notas}
          />
        </fieldset>
      </form>
    </Modal>
  )
}
