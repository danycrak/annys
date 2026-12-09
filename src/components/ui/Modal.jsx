import { useEffect, useId, useRef } from 'react'
import { X } from 'lucide-react'
import './Modal.css'

/**
 * Ventana modal accesible basada en <dialog>: el navegador gestiona el foco,
 * Esc cierra y el foco vuelve al elemento que la abrió.
 */
export default function Modal({ abierto, onCerrar, titulo, children, pie, ancho = 'md' }) {
  const ref = useRef(null)
  const idTitulo = useId()

  useEffect(() => {
    const dialogo = ref.current
    if (!dialogo) return
    if (abierto && !dialogo.open) dialogo.showModal()
    if (!abierto && dialogo.open) dialogo.close()
  }, [abierto])

  return (
    <dialog
      ref={ref}
      className={`modal modal--${ancho}`}
      aria-labelledby={idTitulo}
      onClose={onCerrar}
      onCancel={(e) => {
        e.preventDefault()
        onCerrar?.()
      }}
      onClick={(e) => {
        // Clic en el fondo (fuera de la caja) cierra.
        if (e.target === ref.current) onCerrar?.()
      }}
    >
      <div className="modal__caja">
        <header className="modal__cabecera">
          <h2 id={idTitulo} className="modal__titulo">
            {titulo}
          </h2>
          <button type="button" className="modal__cerrar" onClick={onCerrar} aria-label="Cerrar">
            <X size={20} aria-hidden="true" />
          </button>
        </header>
        <div className="modal__cuerpo">{children}</div>
        {pie && <footer className="modal__pie">{pie}</footer>}
      </div>
    </dialog>
  )
}
