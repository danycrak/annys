import { Link } from 'react-router-dom'
import { ShieldAlert } from 'lucide-react'
import { useAuth } from '@/hooks/useAuth.js'
import { PATHS, panelPorRol } from '@/routes/paths.js'
import './AuthPages.css'

export default function AccessDenied() {
  const { status, role } = useAuth()
  return (
    <section className="contenedor seccion mensaje-acceso">
      <ShieldAlert size={48} className="mensaje-acceso__icono" aria-hidden="true" />
      <h1>Acceso denegado</h1>
      <p className="texto-tenue">No tienes permiso para ver esta sección.</p>
      {status === 'activo' ? (
        <Link className="boton boton--primario" to={panelPorRol(role)}>Ir a mi panel</Link>
      ) : (
        <Link className="boton boton--primario" to={PATHS.login}>Iniciar sesión</Link>
      )}
    </section>
  )
}
