import { Link } from 'react-router-dom'
import { Heart, MessageCircle, Search, ShieldCheck } from 'lucide-react'
import Logo from '@/components/layout/Logo.jsx'
import BotonInstalar from '@/components/pwa/BotonInstalar.jsx'
import { BRAND } from '@/config/brand.js'
import { PATHS } from '@/routes/paths.js'
import './Footer.css'

const ANIO = new Date().getFullYear()

export default function Footer() {
  return (
    <footer className="footer">
      <div className="contenedor footer__rejilla">
        <div className="footer__marca">
          <span className="footer__logo">
            <Logo tamano={64} />
          </span>
          <p>
            <strong>{BRAND.nombre}</strong> · {BRAND.eslogan}. Tecnología, bolsos, accesorios y joyería de
            vendedores locales en un solo lugar.
          </p>
        </div>

        <div>
          <h2 className="footer__titulo">Cómo comprar</h2>
          <ol className="footer__pasos">
            <li>
              <Search size={16} aria-hidden="true" /> Busca el producto que te gusta.
            </li>
            <li>
              <MessageCircle size={16} aria-hidden="true" /> Escribe al vendedor por WhatsApp.
            </li>
            <li>
              <ShieldCheck size={16} aria-hidden="true" /> Acuerda el pago y la entrega directamente con quien vende.
            </li>
          </ol>
        </div>

        <nav aria-label="Pie de página">
          <h2 className="footer__titulo">Explora</h2>
          <ul className="footer__enlaces">
            <li>
              <Link to={PATHS.inicio}>Inicio</Link>
            </li>
            <li>
              <Link to={PATHS.catalogo}>Catálogo</Link>
            </li>
            <li>
              <Link to={PATHS.login}>Acceso vendedores</Link>
            </li>
          </ul>
          <BotonInstalar className="footer__instalar" />
        </nav>
      </div>

      <div className="contenedor footer__legal">
        <p>
          © {ANIO} {BRAND.nombre}. Hecho con <Heart size={14} aria-label="cariño" className="footer__corazon" /> en
          Ecuador.
        </p>
        <p>Precios en dólares (USD). La disponibilidad se confirma con cada vendedor.</p>
      </div>
    </footer>
  )
}
