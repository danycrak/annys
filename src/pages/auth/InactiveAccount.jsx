import { Navigate, useNavigate } from 'react-router-dom'
import { UserX } from 'lucide-react'
import Button from '@/components/ui/Button.jsx'
import LoadingScreen from '@/components/auth/LoadingScreen.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { PATHS, panelPorRol } from '@/routes/paths.js'
import './AuthPages.css'

export default function InactiveAccount() {
  const { status, role, signOut } = useAuth()
  const navigate = useNavigate()

  if (status === 'cargando') return <LoadingScreen />
  if (status === 'sin-sesion') return <Navigate to={PATHS.login} replace />
  if (status === 'activo') return <Navigate to={panelPorRol(role)} replace />

  const salir = async () => {
    await signOut()
    navigate(PATHS.login, { replace: true })
  }

  return (
    <section className="contenedor seccion mensaje-acceso">
      <UserX size={48} className="mensaje-acceso__icono" aria-hidden="true" />
      <h1>{status === 'error' ? 'No se pudo comprobar tu cuenta' : 'Tu cuenta no está activa'}</h1>
      <p className="texto-tenue">
        {status === 'error'
          ? 'Revisa tu conexión e inténtalo de nuevo.'
          : status === 'sin-perfil'
          ? 'Tu usuario no tiene un perfil en ANNYS.'
          : 'Tu cuenta existe, pero todavía no está activada o fue desactivada.'}{' '}
        {status !== 'error' && 'Pide al administrador que la revise.'}
      </p>
      <Button variante="contorno" onClick={salir}>Cerrar sesión</Button>
    </section>
  )
}
