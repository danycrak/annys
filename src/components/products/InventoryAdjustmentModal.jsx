import { useState } from 'react'
import { Save } from 'lucide-react'
import Alert from '@/components/ui/Alert.jsx'
import Button from '@/components/ui/Button.jsx'
import FormField from '@/components/ui/FormField.jsx'
import Modal from '@/components/ui/Modal.jsx'
import {
  OPERACIONES,
  mensajeErrorInventario,
  moverInventario,
  stockResultante,
} from '@/services/inventoryService.js'
import './InventoryAdjustmentModal.css'

/**
 * Registrar un movimiento de inventario de un producto.
 * producto: { id, nombre, stock }. onHecho(movimiento) tras guardar.
 * La vista previa es orientativa: el cálculo y las validaciones reales los hace la base.
 */
export default function InventoryAdjustmentModal({ producto, onCerrar, onHecho }) {
  const [operacion, setOperacion] = useState('entrada')
  const [cantidad, setCantidad] = useState('')
  const [motivo, setMotivo] = useState('')
  const [errores, setErrores] = useState({})
  const [errorGeneral, setErrorGeneral] = useState(null)
  const [guardando, setGuardando] = useState(false)

  const op = OPERACIONES[operacion]
  const resultado = cantidad === '' ? null : stockResultante(operacion, producto.stock, cantidad)

  const validar = () => {
    const e = {}
    const n = Number(cantidad)
    if (cantidad === '' || !Number.isInteger(n)) e.cantidad = 'Escribe un número entero.'
    else if (operacion === 'correccion' ? n < 0 : n <= 0)
      e.cantidad = operacion === 'correccion' ? 'No puede ser negativo.' : 'Debe ser mayor que cero.'
    else if (n > 100000) e.cantidad = 'Cantidad demasiado grande.'
    else if (operacion === 'salida' && n > producto.stock)
      e.cantidad = `Solo hay ${producto.stock} ${producto.stock === 1 ? 'unidad' : 'unidades'}.`
    else if (operacion === 'correccion' && n === producto.stock)
      e.cantidad = 'Es igual al stock actual: no hay nada que corregir.'
    const m = motivo.trim()
    if (op.motivoObligatorio && m.length < 3) e.motivo = 'Indica el motivo (al menos 3 caracteres).'
    if (m.length > 300) e.motivo = 'Máximo 300 caracteres.'
    return e
  }

  const guardar = async (ev) => {
    ev.preventDefault()
    const e = validar()
    setErrores(e)
    setErrorGeneral(null)
    if (Object.keys(e).length) return
    setGuardando(true)
    try {
      const mov = await moverInventario({ productId: producto.id, operacion, cantidad, motivo })
      onHecho(mov)
    } catch (error) {
      console.error(error)
      setErrorGeneral(mensajeErrorInventario(error))
      setGuardando(false)
    }
  }

  return (
    <Modal
      abierto
      onCerrar={guardando ? undefined : onCerrar}
      titulo="Registrar movimiento de inventario"
      pie={
        <>
          <Button variante="contorno" onClick={onCerrar} disabled={guardando}>
            Cancelar
          </Button>
          <Button type="submit" form="form-inventario" icono={Save} cargando={guardando}>
            Registrar
          </Button>
        </>
      }
    >
      <form id="form-inventario" className="form-inventario" onSubmit={guardar} noValidate>
        <p className="form-inventario__producto">
          <strong>{producto.nombre}</strong>
          <span className="texto-tenue">
            Stock actual: <span className="cifra">{producto.stock}</span>
          </span>
        </p>
        {errorGeneral && <Alert tipo="error">{errorGeneral}</Alert>}

        <fieldset className="form-inventario__operaciones" disabled={guardando}>
          <legend className="campo__etiqueta">Tipo de movimiento</legend>
          {Object.entries(OPERACIONES).map(([clave, o]) => (
            <label key={clave} className={`opcion-inventario ${operacion === clave ? 'is-elegida' : ''}`}>
              <input
                type="radio"
                name="operacion"
                value={clave}
                checked={operacion === clave}
                onChange={() => {
                  setOperacion(clave)
                  setErrores({})
                }}
              />
              <span>
                <strong>{o.texto}</strong>
                <small className="texto-tenue">{o.ayuda}</small>
              </span>
            </label>
          ))}
        </fieldset>

        <FormField
          etiqueta={op.etiquetaCantidad}
          type="number"
          inputMode="numeric"
          min={operacion === 'correccion' ? 0 : 1}
          step="1"
          value={cantidad}
          onChange={(e) => {
            setCantidad(e.target.value)
            setErrores((x) => ({ ...x, cantidad: undefined }))
          }}
          error={errores.cantidad}
          disabled={guardando}
        />
        <FormField
          as="textarea"
          rows={2}
          etiqueta={op.motivoObligatorio ? 'Motivo (obligatorio)' : 'Motivo (opcional)'}
          value={motivo}
          onChange={(e) => {
            setMotivo(e.target.value)
            setErrores((x) => ({ ...x, motivo: undefined }))
          }}
          error={errores.motivo}
          ayuda="Queda en el historial. Los movimientos no se editan: si te equivocas, registra una corrección."
          maxLength={320}
          disabled={guardando}
        />
        {resultado !== null && resultado >= 0 && !errores.cantidad && (
          <p className="form-inventario__vista" aria-live="polite">
            Stock: <span className="cifra">{producto.stock}</span> → <strong className="cifra">{resultado}</strong>
          </p>
        )}
      </form>
    </Modal>
  )
}
