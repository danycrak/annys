import { Link } from 'react-router-dom'
import { BRAND } from '@/config/brand.js'
import { PATHS } from '@/routes/paths.js'
import './Logo.css'

// El logo se usa siempre como imagen original: nunca se recrea con texto o CSS.
export default function Logo({ tamano = 56, enlace = true }) {
  const imagen = (
    <img
      className="logo"
      src={BRAND.logoWeb}
      alt={BRAND.logoAlt}
      width={tamano}
      height={tamano}
    />
  )
  return enlace ? (
    <Link to={PATHS.inicio} className="logo__enlace" aria-label="Ir al inicio de ANNYS">
      {imagen}
    </Link>
  ) : (
    imagen
  )
}
