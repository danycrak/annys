import { useId } from 'react'
import './FormField.css'

// Campo de formulario con etiqueta, ayuda y mensaje de error accesibles.
export default function FormField({ etiqueta, ayuda, error, as = 'input', ...props }) {
  const id = useId()
  const Control = as
  const idAyuda = ayuda ? `${id}-ayuda` : undefined
  const idError = error ? `${id}-error` : undefined

  return (
    <div className={`campo ${error ? 'campo--error' : ''}`}>
      <label className="campo__etiqueta" htmlFor={id}>
        {etiqueta}
      </label>
      <Control
        id={id}
        className="campo__control"
        aria-invalid={Boolean(error)}
        aria-describedby={[idAyuda, idError].filter(Boolean).join(' ') || undefined}
        {...props}
      />
      {ayuda && !error && (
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
