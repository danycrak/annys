import { CircleAlert, Inbox, LoaderCircle, RotateCcw } from 'lucide-react'
import Button from './Button.jsx'
import './States.css'

/** Estado vacío: explica por qué no hay contenido y, si aplica, qué hacer. */
export function EmptyState({ icono: Icono = Inbox, titulo, children, accion, compacto = false }) {
  return (
    <div className={`estado ${compacto ? 'estado--compacto' : ''}`}>
      <span className="estado__icono" aria-hidden="true">
        <Icono size={compacto ? 22 : 28} />
      </span>
      <p className="estado__titulo">{titulo}</p>
      {children && <div className="estado__texto">{children}</div>}
      {accion && <div className="estado__accion">{accion}</div>}
    </div>
  )
}

/** Error recuperable, con botón para reintentar. */
export function ErrorState({ titulo = 'No se pudo cargar la información', children, onReintentar, compacto = false }) {
  return (
    <div className={`estado estado--error ${compacto ? 'estado--compacto' : ''}`} role="alert">
      <span className="estado__icono" aria-hidden="true">
        <CircleAlert size={compacto ? 22 : 28} />
      </span>
      <p className="estado__titulo">{titulo}</p>
      <div className="estado__texto">{children ?? 'Revisa tu conexión a internet e inténtalo de nuevo.'}</div>
      {onReintentar && (
        <div className="estado__accion">
          <Button variante="contorno" tamano="sm" icono={RotateCcw} onClick={onReintentar}>
            Reintentar
          </Button>
        </div>
      )}
    </div>
  )
}

/** Indicador de carga en línea (para bloques; las rejillas usan esqueletos). */
export function LoadingState({ texto = 'Cargando…' }) {
  return (
    <div className="estado estado--cargando" role="status" aria-live="polite">
      <LoaderCircle size={24} className="estado__girando" aria-hidden="true" />
      <span>{texto}</span>
    </div>
  )
}

/** Bloque gris animado que ocupa el lugar del contenido mientras carga. */
export function Skeleton({ alto = '1rem', ancho = '100%', redondo = false, className = '' }) {
  return (
    <span
      className={`esqueleto ${redondo ? 'esqueleto--redondo' : ''} ${className}`.trim()}
      style={{ height: alto, width: ancho }}
      aria-hidden="true"
    />
  )
}
