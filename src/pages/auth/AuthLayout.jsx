import Logo from '@/components/layout/Logo.jsx'
import { BRAND } from '@/config/brand.js'
import './AuthPages.css'

/** Marco común de las pantallas de acceso: logo original + tarjeta centrada. */
export default function AuthLayout({ titulo, subtitulo, children, pie }) {
  return (
    <section className="acceso">
      <div className="acceso__tarjeta">
        <div className="acceso__marca">
          <Logo tamano={96} />
          <span className="acceso__eslogan">{BRAND.eslogan}</span>
        </div>
        <h1 className="acceso__titulo">{titulo}</h1>
        {subtitulo && <p className="acceso__subtitulo">{subtitulo}</p>}
        {children}
      </div>
      {pie && <div className="acceso__pie">{pie}</div>}
    </section>
  )
}
