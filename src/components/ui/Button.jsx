import { Link } from 'react-router-dom'
import { LoaderCircle } from 'lucide-react'
import './Button.css'

/**
 * Botón base de ANNYS.
 * variante: 'primario' | 'secundario' | 'contorno' | 'fantasma' | 'whatsapp'
 * tamano:   'md' (44 px, por defecto) | 'sm' (36 px, solo en escritorio/tablas)
 * to:       ruta interna (se renderiza como <Link>)
 * href:     enlace externo (se abre en otra pestaña, p. ej. WhatsApp)
 * cargando: muestra un indicador y deshabilita el botón
 * soloIcono: oculta el texto visualmente (sigue disponible para lectores de pantalla)
 */
export default function Button({
  variante = 'primario',
  tamano = 'md',
  icono: Icono,
  to,
  href,
  cargando = false,
  soloIcono = false,
  bloque = false,
  children,
  className = '',
  disabled,
  ...props
}) {
  const clases = [
    'boton',
    `boton--${variante}`,
    tamano === 'sm' && 'boton--sm',
    soloIcono && 'boton--solo-icono',
    bloque && 'boton--bloque',
    className,
  ]
    .filter(Boolean)
    .join(' ')

  const IconoVisible = cargando ? LoaderCircle : Icono
  const contenido = (
    <>
      {IconoVisible && (
        <IconoVisible size={tamano === 'sm' ? 16 : 18} aria-hidden="true" className={cargando ? 'boton__girando' : undefined} />
      )}
      <span className={soloIcono ? 'solo-lectores' : undefined}>{children}</span>
    </>
  )

  if (to && !disabled) {
    return (
      <Link className={clases} to={to} {...props}>
        {contenido}
      </Link>
    )
  }

  if (href && !disabled) {
    return (
      <a className={clases} href={href} target="_blank" rel="noopener noreferrer" {...props}>
        {contenido}
      </a>
    )
  }

  return (
    <button
      type="button"
      className={clases}
      disabled={disabled || cargando}
      aria-busy={cargando || undefined}
      {...props}
    >
      {contenido}
    </button>
  )
}
