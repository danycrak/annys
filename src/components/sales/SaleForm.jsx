import { useMemo, useState } from 'react'
import { Save } from 'lucide-react'
import Alert from '@/components/ui/Alert.jsx'
import Button from '@/components/ui/Button.jsx'
import ConfirmDialog from '@/components/ui/ConfirmDialog.jsx'
import FormField from '@/components/ui/FormField.jsx'
import { METODOS_PAGO, centavos, hoyEcuador, nuevoIdPeticion } from '@/services/salesService.js'
import { formatearFecha } from '@/utils/fechas.js'
import { formatearPrecio } from '@/utils/format.js'
import SaleProductSelector from './SaleProductSelector.jsx'
import SaleSummary from './SaleSummary.jsx'

const IMPORTE = /^\d+(\.\d{1,2})?$/
const importe = (texto) => (String(texto).trim() === '' ? 0 : Number(String(texto).replace(',', '.')))
const importeValido = (texto) => String(texto).trim() === '' || IMPORTE.test(String(texto).replace(',', '.').trim())

/**
 * Formulario de venta. La venta queda siempre a nombre de quien inició sesión.
 * onGuardar(datos) debe llamar a createSale y lanzar el error si falla.
 * Mientras se guarda, el formulario queda bloqueado; el identificador de la petición
 * se mantiene hasta que la venta se registra, así un reintento no la duplica.
 */
export default function SaleForm({ productos, onGuardar, onCancelar, errorServidor }) {
  const hoy = hoyEcuador()
  const [lineas, setLineas] = useState([])
  const [fecha, setFecha] = useState(hoy)
  const [cliente, setCliente] = useState('')
  const [telefono, setTelefono] = useState('')
  const [descuento, setDescuento] = useState('')
  const [pagoInicial, setPagoInicial] = useState('')
  const [metodo, setMetodo] = useState('cash')
  const [notas, setNotas] = useState('')
  const [errores, setErrores] = useState({})
  const [confirmando, setConfirmando] = useState(false)
  const [guardando, setGuardando] = useState(false)
  const [idPeticion] = useState(nuevoIdPeticion)

  const porId = useMemo(() => new Map(productos.map((p) => [p.id, p])), [productos])
  const subtotal = centavos(
    lineas.reduce((t, l) => {
      const p = porId.get(l.productId)
      const n = parseInt(l.cantidad, 10)
      return p && n > 0 ? t + n * p.precio : t
    }, 0),
  )
  const desc = importeValido(descuento) ? importe(descuento) : 0
  const total = centavos(Math.max(subtotal - desc, 0))
  const pagado = importeValido(pagoInicial) ? importe(pagoInicial) : 0

  const limpiarError = (campo) => setErrores((e) => ({ ...e, [campo]: undefined }))

  const validar = () => {
    const e = {}
    if (!lineas.length) e.lineas = 'Agrega al menos un producto.'
    for (const l of lineas) {
      const p = porId.get(l.productId)
      const n = Number(l.cantidad)
      if (!p || !Number.isInteger(n) || n < 1 || n > p.stock) e.lineas = 'Revisa las cantidades marcadas.'
    }
    if (!fecha) e.fecha = 'Indica la fecha de la venta.'
    else if (fecha > hoy) e.fecha = 'La fecha no puede ser futura.'
    if (cliente.trim().length > 150) e.cliente = 'Máximo 150 caracteres.'
    if (telefono.trim() && !/^\+?[\d\s-]{7,20}$/.test(telefono.trim())) e.telefono = 'Escribe solo números (7 a 15 dígitos).'
    if (!importeValido(descuento)) e.descuento = 'Escribe un importe válido (hasta 2 decimales).'
    else if (desc > subtotal) e.descuento = 'El descuento no puede superar el subtotal.'
    if (!importeValido(pagoInicial)) e.pagoInicial = 'Escribe un importe válido (hasta 2 decimales).'
    else if (pagado > total) e.pagoInicial = `No puede superar el total (${formatearPrecio(total)}).`
    if (notas.trim().length > 500) e.notas = 'Máximo 500 caracteres.'
    return e
  }

  const revisar = (ev) => {
    ev.preventDefault()
    const e = validar()
    setErrores(e)
    if (Object.keys(e).length) return
    setConfirmando(true)
  }

  const guardar = async () => {
    if (guardando) return
    setGuardando(true)
    try {
      await onGuardar({ idPeticion, lineas, fecha, cliente, telefono, descuento: desc, pagoInicial: pagado, metodo, notas })
    } catch {
      setGuardando(false)
      setConfirmando(false)
    }
  }

  const unidades = lineas.reduce((t, l) => t + (parseInt(l.cantidad, 10) || 0), 0)

  return (
    <form className="form-venta" onSubmit={revisar} noValidate>
      <div className="form-venta__principal">
        {errorServidor && <Alert tipo="error">{errorServidor}</Alert>}
        <fieldset className="form-venta__grupo" disabled={guardando}>
          <legend>Productos</legend>
          <SaleProductSelector
            productos={productos}
            lineas={lineas}
            onCambiar={(l) => {
              setLineas(l)
              limpiarError('lineas')
            }}
            error={errores.lineas}
            deshabilitado={guardando}
          />
        </fieldset>

        <fieldset className="form-venta__grupo" disabled={guardando}>
          <legend>Datos de la venta</legend>
          <div className="form-venta__fila">
            <FormField
              etiqueta="Fecha de la venta"
              type="date"
              max={hoy}
              value={fecha}
              onChange={(e) => {
                setFecha(e.target.value)
                limpiarError('fecha')
              }}
              error={errores.fecha}
            />
            <FormField
              etiqueta="Descuento (opcional)"
              inputMode="decimal"
              placeholder="0.00"
              value={descuento}
              onChange={(e) => {
                setDescuento(e.target.value)
                limpiarError('descuento')
              }}
              error={errores.descuento}
            />
          </div>
          <div className="form-venta__fila">
            <FormField
              etiqueta="Cliente (opcional)"
              autoComplete="off"
              maxLength={150}
              value={cliente}
              onChange={(e) => {
                setCliente(e.target.value)
                limpiarError('cliente')
              }}
              error={errores.cliente}
            />
            <FormField
              etiqueta="Teléfono del cliente (opcional)"
              type="tel"
              inputMode="tel"
              autoComplete="off"
              maxLength={20}
              value={telefono}
              onChange={(e) => {
                setTelefono(e.target.value)
                limpiarError('telefono')
              }}
              error={errores.telefono}
            />
          </div>
          <FormField
            as="textarea"
            rows={2}
            etiqueta="Observaciones (opcional)"
            ayuda="Por ejemplo: entrega a domicilio, talla, color o referencia del pedido."
            maxLength={500}
            value={notas}
            onChange={(e) => {
              setNotas(e.target.value)
              limpiarError('notas')
            }}
            error={errores.notas}
          />
        </fieldset>

        <fieldset className="form-venta__grupo" disabled={guardando}>
          <legend>Pago recibido ahora</legend>
          <div className="form-venta__fila">
            <FormField
              etiqueta="Monto pagado"
              inputMode="decimal"
              placeholder="0.00"
              ayuda="Déjalo vacío si el cliente aún no paga. Los abonos se registran después en la venta."
              value={pagoInicial}
              onChange={(e) => {
                setPagoInicial(e.target.value)
                limpiarError('pagoInicial')
              }}
              error={errores.pagoInicial}
            />
            <FormField
              as="select"
              etiqueta="Método de pago"
              value={metodo}
              onChange={(e) => setMetodo(e.target.value)}
              disabled={!(pagado > 0)}
            >
              {Object.entries(METODOS_PAGO).map(([valor, texto]) => (
                <option key={valor} value={valor}>
                  {texto}
                </option>
              ))}
            </FormField>
          </div>
          {total > 0 && (
            <Button
              variante="fantasma"
              tamano="sm"
              onClick={() => {
                setPagoInicial(total.toFixed(2))
                limpiarError('pagoInicial')
              }}
            >
              Pagó todo ({formatearPrecio(total)})
            </Button>
          )}
        </fieldset>
      </div>

      <div className="form-venta__lateral">
        <SaleSummary subtotal={subtotal} descuento={desc} total={total} pagado={pagado} />
        <div className="form-venta__acciones">
          <Button type="submit" icono={Save} cargando={guardando} bloque disabled={!productos.length}>
            Registrar venta
          </Button>
          <Button variante="contorno" onClick={onCancelar} disabled={guardando} bloque>
            Cancelar
          </Button>
        </div>
      </div>

      <ConfirmDialog
        abierto={confirmando}
        titulo="¿Registrar esta venta?"
        textoConfirmar="Sí, registrar"
        procesando={guardando}
        onConfirmar={guardar}
        onCancelar={() => setConfirmando(false)}
      >
        <p>
          {unidades} {unidades === 1 ? 'unidad' : 'unidades'} por <strong>{formatearPrecio(total)}</strong>
          {fecha !== hoy ? ` con fecha ${formatearFecha(fecha)}` : ''}.
        </p>
        <p>
          {pagado >= total && total > 0
            ? 'Queda pagada por completo.'
            : pagado > 0
              ? `Pagado ahora: ${formatearPrecio(pagado)}. Saldo pendiente: ${formatearPrecio(total - pagado)}.`
              : `Queda por cobrar: ${formatearPrecio(total)}.`}
        </p>
        <p className="texto-tenue">El stock se descuenta al confirmar. Para deshacerla después tendrás que anularla.</p>
      </ConfirmDialog>
    </form>
  )
}
