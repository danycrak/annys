import { useId, useState } from 'react'
import { Save } from 'lucide-react'
import CategorySelect from '@/components/categories/CategorySelect.jsx'
import Alert from '@/components/ui/Alert.jsx'
import Button from '@/components/ui/Button.jsx'
import FormField from '@/components/ui/FormField.jsx'
import { useDatos } from '@/hooks/useDatos.js'
import { listSellers } from '@/services/panelService.js'
import { formatearPrecio } from '@/utils/format.js'
import './ProductForm.css'

const limpiar = (t) => t.replace(/\s+/g, ' ').trim()
const esEntero = (v) => v !== '' && Number.isInteger(Number(v))
const dinero = (v) => (v === '' ? NaN : Number(String(v).replace(',', '.')))

function estadoInicial(producto) {
  return {
    nombre: producto?.nombre ?? '',
    descripcion: producto?.descripcion ?? '',
    categoryId: producto?.categoryId ?? '',
    precio: producto ? String(producto.precio) : '',
    costo: producto ? String(producto.costo) : '',
    stockInicial: '0',
    minimo: producto ? String(producto.minimo) : '1',
    activo: producto?.activo ?? true,
    destacado: producto?.destacado ?? false,
    sellerId: producto?.sellerId ?? '',
  }
}

/** Validación del lado del navegador (la base vuelve a validar todo). */
function validarProducto(v, { creando, eligeVendedor }) {
  const e = {}
  const nombre = limpiar(v.nombre)
  if (nombre.length < 2) e.nombre = 'Escribe un nombre de al menos 2 caracteres.'
  else if (nombre.length > 150) e.nombre = 'Máximo 150 caracteres.'
  if (v.descripcion.trim().length > 2000) e.descripcion = 'Máximo 2000 caracteres.'
  const precio = dinero(v.precio)
  const costo = dinero(v.costo)
  if (!Number.isFinite(precio) || precio <= 0) e.precio = 'Escribe un precio mayor que cero.'
  else if (precio > 99999999) e.precio = 'Precio demasiado alto.'
  if (!Number.isFinite(costo) || costo < 0) e.costo = 'Escribe el costo (0 si no lo sabes).'
  else if (costo > 99999999) e.costo = 'Costo demasiado alto.'
  if (creando && (!esEntero(v.stockInicial) || Number(v.stockInicial) < 0 || Number(v.stockInicial) > 100000))
    e.stockInicial = 'Escribe un número entero de 0 en adelante.'
  if (!esEntero(v.minimo) || Number(v.minimo) < 0 || Number(v.minimo) > 100000)
    e.minimo = 'Escribe un número entero de 0 en adelante.'
  if (eligeVendedor && !v.sellerId) e.sellerId = 'Elige a quién pertenece el producto.'
  return e
}

/**
 * Formulario de producto (crear y editar).
 * - producto: null al crear; el producto de productsService.getProduct al editar.
 * - eligeVendedor: solo el admin, y solo al crear (el dueño no se cambia después).
 * - onEnviar(datos) debe devolver una promesa; si lanza, el error lo muestra la página.
 * El stock no se edita aquí: al crear se indica el stock inicial (queda registrado como movimiento)
 * y después solo cambia con movimientos de inventario.
 */
export default function ProductForm({ producto, eligeVendedor = false, onEnviar, errorGeneral, textoBoton }) {
  const creando = !producto
  const [v, setV] = useState(() => estadoInicial(producto))
  const [errores, setErrores] = useState({})
  const [guardando, setGuardando] = useState(false)
  const idVendedor = useId()
  const vendedores = useDatos(() => (eligeVendedor ? listSellers() : Promise.resolve([])), [eligeVendedor])

  const cambiar = (campo) => (e) => {
    const valor = e?.target ? (e.target.type === 'checkbox' ? e.target.checked : e.target.value) : e
    setV((a) => ({ ...a, [campo]: valor }))
    if (errores[campo]) setErrores((a) => ({ ...a, [campo]: undefined }))
  }

  const precio = dinero(v.precio)
  const costo = dinero(v.costo)
  const margen =
    Number.isFinite(precio) && Number.isFinite(costo) && precio > 0
      ? { ganancia: precio - costo, porcentaje: Math.round(((precio - costo) / precio) * 100) }
      : null

  const enviar = async (ev) => {
    ev.preventDefault()
    const e = validarProducto(v, { creando, eligeVendedor })
    setErrores(e)
    if (Object.keys(e).length) {
      ev.currentTarget.querySelector('[aria-invalid="true"]')?.focus()
      return
    }
    setGuardando(true)
    try {
      await onEnviar({
        nombre: limpiar(v.nombre),
        descripcion: v.descripcion.trim(),
        categoryId: v.categoryId || null,
        precio: Math.round(precio * 100) / 100,
        costo: Math.round(costo * 100) / 100,
        stockInicial: Number(v.stockInicial),
        minimo: Number(v.minimo),
        activo: v.activo,
        destacado: v.destacado,
        sellerId: v.sellerId || null,
      })
    } finally {
      setGuardando(false)
    }
  }

  return (
    <form className="form-producto" onSubmit={enviar} noValidate aria-label={creando ? 'Nuevo producto' : 'Datos del producto'}>
      {errorGeneral && <Alert tipo="error">{errorGeneral}</Alert>}

      {eligeVendedor && (
        <div className={`campo ${errores.sellerId ? 'campo--error' : ''}`}>
          <label className="campo__etiqueta" htmlFor={idVendedor}>
            Vendedor
          </label>
          <select
            id={idVendedor}
            className="campo__control"
            value={v.sellerId}
            onChange={cambiar('sellerId')}
            aria-invalid={Boolean(errores.sellerId)}
            aria-describedby={`${idVendedor}-m`}
          >
            <option value="">{vendedores.datos ? 'Elige un vendedor' : 'Cargando…'}</option>
            {(vendedores.datos ?? [])
              .filter((s) => s.active)
              .map((s) => (
                <option key={s.id} value={s.id}>
                  {s.full_name}
                </option>
              ))}
          </select>
          {errores.sellerId ? (
            <small id={`${idVendedor}-m`} className="campo__mensaje-error" role="alert">
              {errores.sellerId}
            </small>
          ) : (
            <small id={`${idVendedor}-m`} className="campo__ayuda">
              El dueño no se puede cambiar después.
            </small>
          )}
        </div>
      )}

      <FormField
        etiqueta="Nombre"
        value={v.nombre}
        onChange={cambiar('nombre')}
        error={errores.nombre}
        maxLength={150}
        required
        autoComplete="off"
      />
      <FormField
        as="textarea"
        etiqueta="Descripción (opcional)"
        value={v.descripcion}
        onChange={cambiar('descripcion')}
        error={errores.descripcion}
        ayuda="Material, medidas, colores… Lo verá el público."
        maxLength={2000}
        rows={4}
      />
      <CategorySelect valor={v.categoryId} onCambiar={cambiar('categoryId')} categoriaActual={producto?.categoria} />

      <div className="form-producto__fila">
        <FormField
          etiqueta="Precio de venta (USD)"
          inputMode="decimal"
          value={v.precio}
          onChange={cambiar('precio')}
          error={errores.precio}
          ayuda="Lo ve el público."
          required
        />
        <FormField
          etiqueta="Costo (USD)"
          inputMode="decimal"
          value={v.costo}
          onChange={cambiar('costo')}
          error={errores.costo}
          ayuda="Privado: solo tú y el administrador."
          required
        />
      </div>
      {margen && (
        <p className={`form-producto__margen ${margen.ganancia < 0 ? 'texto-error' : 'texto-tenue'}`} aria-live="polite">
          {margen.ganancia < 0
            ? `Atención: el precio es menor que el costo (pierdes ${formatearPrecio(-margen.ganancia)} por unidad).`
            : `Ganancia por unidad: ${formatearPrecio(margen.ganancia)} (${margen.porcentaje} % del precio).`}
        </p>
      )}

      <div className="form-producto__fila">
        {creando && (
          <FormField
            etiqueta="Stock inicial"
            inputMode="numeric"
            value={v.stockInicial}
            onChange={cambiar('stockInicial')}
            error={errores.stockInicial}
            ayuda="Queda registrado en el historial de inventario."
          />
        )}
        <FormField
          etiqueta="Stock mínimo"
          inputMode="numeric"
          value={v.minimo}
          onChange={cambiar('minimo')}
          error={errores.minimo}
          ayuda="Con esta cantidad o menos se avisa «Stock bajo»."
        />
      </div>
      {!creando && (
        <p className="texto-tenue form-producto__nota">
          Stock actual: {producto.stock}. Para cambiarlo registra un movimiento en la sección Inventario.
        </p>
      )}

      <fieldset className="form-producto__opciones">
        <legend className="campo__etiqueta">Visibilidad</legend>
        <label className="form-producto__check">
          <input type="checkbox" checked={v.activo} onChange={cambiar('activo')} />
          <span>
            Publicado <small className="texto-tenue">(aparece en el catálogo si tiene stock)</small>
          </span>
        </label>
        <label className="form-producto__check">
          <input type="checkbox" checked={v.destacado} onChange={cambiar('destacado')} />
          <span>
            Destacado <small className="texto-tenue">(aparece en «Destacados» de la portada)</small>
          </span>
        </label>
      </fieldset>

      <div className="form-producto__acciones">
        <Button type="submit" icono={Save} cargando={guardando}>
          {textoBoton ?? (creando ? 'Crear producto' : 'Guardar cambios')}
        </Button>
      </div>
    </form>
  )
}
