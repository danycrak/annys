import './Badge.css'

/** Insignia de estado. tono: 'neutro' | 'marca' | 'exito' | 'aviso' | 'error' | 'info' */
export default function Badge({ tono = 'neutro', icono: Icono, children, className = '' }) {
  return (
    <span className={`insignia insignia--${tono} ${className}`.trim()}>
      {Icono && <Icono size={14} aria-hidden="true" />}
      {children}
    </span>
  )
}
