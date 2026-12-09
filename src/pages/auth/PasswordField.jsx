import { useId, useState } from 'react'
import { Eye, EyeOff } from 'lucide-react'

/** Campo de contraseña con botón mostrar/ocultar (usa los estilos de FormField). */
export default function PasswordField({ etiqueta, error, ayuda, ...props }) {
  const id = useId()
  const [visible, setVisible] = useState(false)
  const idError = error ? `${id}-error` : undefined
  const idAyuda = ayuda && !error ? `${id}-ayuda` : undefined

  return (
    <div className={`campo ${error ? 'campo--error' : ''}`}>
      <label className="campo__etiqueta" htmlFor={id}>
        {etiqueta}
      </label>
      <div className="campo-password">
        <input
          id={id}
          type={visible ? 'text' : 'password'}
          className="campo__control"
          aria-invalid={Boolean(error)}
          aria-describedby={[idAyuda, idError].filter(Boolean).join(' ') || undefined}
          {...props}
        />
        <button
          type="button"
          className="campo-password__boton"
          onClick={() => setVisible((v) => !v)}
          aria-label={visible ? 'Ocultar contraseña' : 'Mostrar contraseña'}
          aria-pressed={visible}
        >
          {visible ? <EyeOff size={18} aria-hidden="true" /> : <Eye size={18} aria-hidden="true" />}
        </button>
      </div>
      {idAyuda && (
        <small id={idAyuda} className="campo__ayuda">
          {ayuda}
        </small>
      )}
      {error && (
        <small id={idError} className="campo__mensaje-error" role="alert">
          {error}
        </small>
      )}
    </div>
  )
}
