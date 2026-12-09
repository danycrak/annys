import { useState } from 'react'
import Alert from '@/components/ui/Alert.jsx'
import Button from '@/components/ui/Button.jsx'
import FormField from '@/components/ui/FormField.jsx'
import Modal from '@/components/ui/Modal.jsx'
import {
  CATEGORIAS_GASTO,
  METODOS_GASTO,
  actualizarGasto,
  crearGasto,
  mensajeErrorGasto,
  validarGasto,
} from '@/services/expensesService.js'
import { hoyEc } from '@/utils/periodos.js'

const inicial = (g) => ({
  descripcion: g?.description ?? '',
  categoria: CATEGORIAS_GASTO.includes(g?.expense_category) ? g.expense_category : '',
  monto: g ? String(g.amount) : '',
  fecha: g?.expense_date ?? hoyEc(),
  metodo: g?.payment_method && METODOS_GASTO[g.payment_method] ? g.payment_method : g ? '' : 'efectivo',
  notas: g?.notes ?? '',
  vendedor: g?.seller_id ?? '',
})

/**
 * Alta o edición de un gasto en una ventana modal.
 * gasto: null para uno nuevo. vendedores: lista (solo admin) para elegir de quién es el gasto.
 */
export default function ExpenseForm({ abierto, gasto, miId, vendedores, onCerrar, onGuardado }) {
  const [valores, setValores] = useState(() => inicial(gasto))
  const [errores, setErrores] = useState({})
  const [errorGeneral, setErrorGeneral] = useState(null)
  const [guardando, setGuardando] = useState(false)
  const hoy = hoyEc()
  const cambiar = (campo) => (e) => setValores((v) => ({ ...v, [campo]: e.target.value }))
  const categoriaAntigua = gasto?.expense_category && !CATEGORIAS_GASTO.includes(gasto.expense_category)

  const guardar = async (e) => {
    e.preventDefault()
    const errs = validarGasto(valores, hoy)
    setErrores(errs)
    if (Object.keys(errs).length) return
    setGuardando(true)
    setErrorGeneral(null)
    try {
      if (gasto) await actualizarGasto(gasto.id, valores)
      else await crearGasto(valores, valores.vendedor || miId)
      onGuardado(gasto ? 'Gasto actualizado.' : 'Gasto registrado.')
    } catch (err) {
      setErrorGeneral(mensajeErrorGasto(err))
    } finally {
      setGuardando(false)
    }
  }

  return (
    <Modal
      abierto={abierto}
      onCerrar={() => !guardando && onCerrar()}
      titulo={gasto ? 'Editar gasto' : 'Nuevo gasto'}
      pie={
        <>
          <Button variante="contorno" onClick={onCerrar} disabled={guardando}>
            Cancelar
          </Button>
          <Button type="submit" form="form-gasto" cargando={guardando}>
            Guardar
          </Button>
        </>
      }
    >
      <form id="form-gasto" onSubmit={guardar} noValidate className="formulario-gasto">
        {errorGeneral && <Alert tipo="error">{errorGeneral}</Alert>}
        <Alert tipo="info">
          Comprar mercadería para vender <strong>no</strong> es un gasto: regístrala como entrada de inventario. Su costo se
          descuenta solo cuando la vendes.
        </Alert>
        {vendedores?.length > 0 && !gasto && (
          <FormField as="select" etiqueta="Vendedor" value={valores.vendedor || miId} onChange={cambiar('vendedor')}>
            {vendedores.map((v) => (
              <option key={v.id} value={v.id}>
                {v.full_name}
              </option>
            ))}
          </FormField>
        )}
        <FormField
          etiqueta="Descripción"
          value={valores.descripcion}
          onChange={cambiar('descripcion')}
          maxLength={200}
          error={errores.descripcion}
          placeholder="Ej.: Envío de pedidos a Quito"
        />
        <FormField
          as="select"
          etiqueta="Categoría"
          value={valores.categoria}
          onChange={cambiar('categoria')}
          error={errores.categoria}
          ayuda={categoriaAntigua ? `Categoría anterior: «${gasto.expense_category}». Elige una de la lista.` : undefined}
        >
          <option value="">Elige una categoría</option>
          {CATEGORIAS_GASTO.map((c) => (
            <option key={c} value={c}>
              {c}
            </option>
          ))}
        </FormField>
        <div className="formulario-gasto__fila">
          <FormField
            etiqueta="Monto (USD)"
            inputMode="decimal"
            value={valores.monto}
            onChange={cambiar('monto')}
            error={errores.monto}
          />
          <FormField
            etiqueta="Fecha del gasto"
            type="date"
            max={hoy}
            value={valores.fecha}
            onChange={cambiar('fecha')}
            error={errores.fecha}
          />
        </div>
        <FormField as="select" etiqueta="Forma de pago" value={valores.metodo} onChange={cambiar('metodo')}>
          <option value="">Sin indicar</option>
          {Object.entries(METODOS_GASTO).map(([v, t]) => (
            <option key={v} value={v}>
              {t}
            </option>
          ))}
        </FormField>
        <FormField
          as="textarea"
          etiqueta="Notas (opcional)"
          rows={2}
          maxLength={500}
          value={valores.notas}
          onChange={cambiar('notas')}
          error={errores.notas}
        />
      </form>
    </Modal>
  )
}
