import { useState } from 'react'
import { Undo2 } from 'lucide-react'
import Alert from '@/components/ui/Alert.jsx'
import Button from '@/components/ui/Button.jsx'
import FormField from '@/components/ui/FormField.jsx'
import Modal from '@/components/ui/Modal.jsx'
import {
  METODOS_PAGO,
  cancelSale,
  mensajeErrorVenta,
  nuevoIdPeticion,
  previaDevolucion,
  returnSaleItems,
} from '@/services/salesService.js'
import { formatearPrecio } from '@/utils/format.js'

/**
 * Devolución (parcial o total) o anulación de una venta.
 * - Devolución: eliges productos y cantidades; vuelven al stock con un movimiento "Devolución".
 * - Anulación: la venta no se concretó; vuelve todo lo pendiente y se reembolsa lo cobrado.
 * La venta original y su detalle nunca se borran. Si lo cobrado supera el nuevo total,
 * se registra el reembolso de la diferencia.
 * modo: 'devolucion' | 'anulacion'. venta: getSale(). onHecho(resultado).
 */
export default function SaleCancellationDialog({ venta, modo, onCerrar, onHecho }) {
  const anular = modo === 'anulacion'
  const [unidades, setUnidades] = useState({})
  const [motivo, setMotivo] = useState('')
  const [metodo, setMetodo] = useState('cash')
  const [errores, setErrores] = useState({})
  const [errorGeneral, setErrorGeneral] = useState(null)
  const [guardando, setGuardando] = useState(false)
  const [idPeticion] = useState(nuevoIdPeticion)

  const pendientes = venta.items.filter((i) => i.pendiente > 0)
  const todas = Object.fromEntries(pendientes.map((i) => [i.id, i.pendiente]))
  const elegidas = anular ? todas : unidades
  const previa = previaDevolucion(venta, elegidas)
  const hayUnidades = Object.values(elegidas).some((n) => Number(n) > 0)

  const validar = () => {
    const e = {}
    if (!anular) {
      for (const i of pendientes) {
        const t = unidades[i.id]
        if (t === undefined || t === '') continue
        const n = Number(t)
        if (!Number.isInteger(n) || n < 0 || n > i.pendiente) e[i.id] = `Entre 0 y ${i.pendiente}.`
      }
      if (!hayUnidades && !Object.keys(e).length) e.unidades = 'Indica cuántas unidades se devuelven.'
    }
    const m = motivo.trim()
    if (m.length < 3) e.motivo = 'Indica el motivo (al menos 3 caracteres).'
    else if (m.length > 500) e.motivo = 'Máximo 500 caracteres.'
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
      const resultado = anular
        ? await cancelSale({ ventaId: venta.id, motivo, metodoReembolso: metodo, idPeticion })
        : await returnSaleItems({
            ventaId: venta.id,
            lineas: Object.entries(unidades)
              .filter(([, n]) => Number(n) > 0)
              .map(([saleItemId, cantidad]) => ({ saleItemId, cantidad })),
            motivo,
            metodoReembolso: metodo,
            idPeticion,
          })
      onHecho(resultado)
    } catch (error) {
      console.error(error)
      setErrorGeneral(mensajeErrorVenta(error))
      setGuardando(false)
    }
  }

  return (
    <Modal
      abierto
      ancho="md"
      onCerrar={guardando ? undefined : onCerrar}
      titulo={anular ? `Anular venta ${venta.sale_number}` : `Devolución · ${venta.sale_number}`}
      pie={
        <>
          <Button variante="contorno" onClick={onCerrar} disabled={guardando}>
            Cancelar
          </Button>
          <Button type="submit" form="form-devolucion" variante="peligro" icono={Undo2} cargando={guardando}>
            {anular ? 'Anular venta' : 'Registrar devolución'}
          </Button>
        </>
      }
    >
      <form id="form-devolucion" className="form-modal-venta" onSubmit={guardar} noValidate>
        {errorGeneral && <Alert tipo="error">{errorGeneral}</Alert>}
        <p className="texto-tenue">
          {anular
            ? 'Úsalo si la venta no se concretó. Todo lo pendiente vuelve al stock. La venta queda registrada como anulada; no se borra.'
            : 'Elige qué productos devolvió el cliente. Vuelven al stock y quedan registrados con el motivo.'}
        </p>
        <fieldset disabled={guardando}>
          {anular ? (
            <ul className="lista-devolucion">
              {pendientes.map((i) => (
                <li key={i.id}>
                  <span>{i.product_name}</span>
                  <span className="cifra">
                    {i.pendiente} × {formatearPrecio(i.unit_price)}
                  </span>
                </li>
              ))}
            </ul>
          ) : (
            <ul className="lista-devolucion">
              {pendientes.map((i) => (
                <li key={i.id}>
                  <label htmlFor={`dev-${i.id}`}>
                    {i.product_name}
                    <small className="texto-tenue">
                      {' '}
                      · vendidas {i.quantity}
                      {i.devuelto ? `, ya devueltas ${i.devuelto}` : ''}
                    </small>
                  </label>
                  <input
                    id={`dev-${i.id}`}
                    type="number"
                    inputMode="numeric"
                    min="0"
                    max={i.pendiente}
                    step="1"
                    placeholder="0"
                    className="campo__control lista-devolucion__input"
                    aria-invalid={Boolean(errores[i.id])}
                    value={unidades[i.id] ?? ''}
                    onChange={(e) => {
                      setUnidades((u) => ({ ...u, [i.id]: e.target.value }))
                      setErrores((x) => ({ ...x, [i.id]: undefined, unidades: undefined }))
                    }}
                  />
                  {errores[i.id] && (
                    <small className="campo__mensaje-error" role="alert">
                      {errores[i.id]}
                    </small>
                  )}
                </li>
              ))}
            </ul>
          )}
          {errores.unidades && (
            <p className="campo__mensaje-error" role="alert">
              {errores.unidades}
            </p>
          )}
          <FormField
            as="textarea"
            rows={2}
            etiqueta="Motivo (obligatorio)"
            maxLength={500}
            value={motivo}
            onChange={(e) => {
              setMotivo(e.target.value)
              setErrores((x) => ({ ...x, motivo: undefined }))
            }}
            error={errores.motivo}
          />
          {hayUnidades && (
            <div className="previa-devolucion" aria-live="polite">
              <p>
                Se descuenta del total: <strong className="cifra">{formatearPrecio(previa.devuelto)}</strong>
                {venta.discount > 0 && !previa.total ? ' (con el descuento proporcional)' : ''}. Nuevo total:{' '}
                <strong className="cifra">{formatearPrecio(previa.netoDespues)}</strong>.
              </p>
              {previa.reembolso > 0 ? (
                <>
                  <p>
                    Hay que devolver al cliente <strong className="cifra">{formatearPrecio(previa.reembolso)}</strong>: quedará
                    registrado como reembolso.
                  </p>
                  <FormField
                    as="select"
                    etiqueta="Cómo se devuelve el dinero"
                    value={metodo}
                    onChange={(e) => setMetodo(e.target.value)}
                  >
                    {Object.entries(METODOS_PAGO).map(([valor, texto]) => (
                      <option key={valor} value={valor}>
                        {texto}
                      </option>
                    ))}
                  </FormField>
                </>
              ) : (
                <p className="texto-tenue">No hay dinero que devolver.</p>
              )}
            </div>
          )}
        </fieldset>
      </form>
    </Modal>
  )
}
