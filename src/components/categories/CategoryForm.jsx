import { useState } from 'react'
import { Save } from 'lucide-react'
import Alert from '@/components/ui/Alert.jsx'
import Button from '@/components/ui/Button.jsx'
import FormField from '@/components/ui/FormField.jsx'
import Modal from '@/components/ui/Modal.jsx'
import { ICONOS_CATEGORIA } from '@/components/catalog/iconoCategoria.js'
import { LIMITES_CATEGORIA, validarCategoria } from '@/utils/categorias.js'
import './CategoryForm.css'

/**
 * Formulario de crear/editar categoría en un Modal.
 * categoria: null = nueva. existentes: todas las categorías (para avisar duplicados).
 * onGuardar(datos) debe devolver una promesa; si falla, lanza un Error con mensaje para la persona.
 */
export default function CategoryForm({ abierto, categoria, existentes, onGuardar, onCerrar }) {
  const [form, setForm] = useState(() => ({
    name: categoria?.name ?? '',
    description: categoria?.description ?? '',
    icon: categoria?.icon ?? '',
  }))
  const [errores, setErrores] = useState({})
  const [errorGeneral, setErrorGeneral] = useState(null)
  const [avisoConfirmado, setAvisoConfirmado] = useState(null)
  const [guardando, setGuardando] = useState(false)

  const { aviso } = validarCategoria(form, existentes, categoria?.id)
  const cambiar = (campo) => (e) => {
    setForm((f) => ({ ...f, [campo]: e.target.value }))
    setErrores((er) => ({ ...er, [campo]: undefined }))
    setErrorGeneral(null)
  }

  const enviar = async (e) => {
    e.preventDefault()
    const { datos, errores: nuevos, aviso: avisoActual } = validarCategoria(form, existentes, categoria?.id)
    setErrores(nuevos)
    if (Object.keys(nuevos).length) return
    // Un nombre que solo cambia en tildes se guarda al confirmar por segunda vez.
    if (avisoActual && avisoConfirmado !== datos.name) {
      setAvisoConfirmado(datos.name)
      return
    }
    setGuardando(true)
    try {
      await onGuardar(datos)
    } catch (error) {
      setErrorGeneral(error.message)
      setGuardando(false)
    }
  }

  const esperandoConfirmacion = aviso && avisoConfirmado === form.name.trim().replace(/\s+/g, ' ')

  return (
    <Modal
      abierto={abierto}
      onCerrar={guardando ? undefined : onCerrar}
      titulo={categoria ? 'Editar categoría' : 'Nueva categoría'}
      pie={
        <>
          <Button variante="contorno" onClick={onCerrar} disabled={guardando}>
            Cancelar
          </Button>
          <Button type="submit" form="form-categoria" icono={Save} cargando={guardando}>
            {esperandoConfirmacion ? 'Sí, guardar igualmente' : categoria ? 'Guardar cambios' : 'Crear categoría'}
          </Button>
        </>
      }
    >
      <form id="form-categoria" className="form-categoria" onSubmit={enviar} noValidate>
        {errorGeneral && <Alert tipo="error">{errorGeneral}</Alert>}
        <FormField
          etiqueta="Nombre"
          value={form.name}
          onChange={cambiar('name')}
          error={errores.name}
          ayuda={`Obligatorio. De ${LIMITES_CATEGORIA.nombreMin} a ${LIMITES_CATEGORIA.nombreMax} caracteres.`}
          maxLength={LIMITES_CATEGORIA.nombreMax + 10}
          required
          disabled={guardando}
          autoFocus
        />
        {aviso && !errores.name && <Alert tipo="aviso">{aviso}</Alert>}
        <FormField
          as="textarea"
          etiqueta="Descripción"
          value={form.description}
          onChange={cambiar('description')}
          error={errores.description}
          ayuda={`Opcional. Se muestra en la tienda. ${form.description.trim().length}/${LIMITES_CATEGORIA.descripcionMax}`}
          rows={3}
          disabled={guardando}
        />
        <fieldset className="form-categoria__iconos" disabled={guardando}>
          <legend className="campo__etiqueta">Icono</legend>
          <div className="form-categoria__rejilla" role="radiogroup">
            {ICONOS_CATEGORIA.map(({ valor, texto, Icono }) => (
              <label key={valor} className={`icono-opcion ${form.icon === valor ? 'is-elegido' : ''}`} title={texto}>
                <input
                  type="radio"
                  name="icono"
                  value={valor}
                  checked={form.icon === valor}
                  onChange={cambiar('icon')}
                  className="solo-lectores"
                />
                <Icono size={22} aria-hidden="true" />
                <span className="icono-opcion__texto">{texto}</span>
              </label>
            ))}
          </div>
          <small className="campo__ayuda">Opcional. Si no eliges uno, se usa uno según el nombre.</small>
        </fieldset>
      </form>
    </Modal>
  )
}
