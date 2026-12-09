import { Navigate, Outlet, useLocation } from 'react-router-dom'
import { useAuth } from '@/hooks/useAuth.js'
import LoadingScreen from '@/components/auth/LoadingScreen.jsx'
import Button from '@/components/ui/Button.jsx'
import { PATHS } from '@/routes/paths.js'

/**
 * Protege rutas privadas. Comprueba, en este orden:
 *   1. que haya sesión,
 *   2. que exista el perfil y esté activo,
 *   3. que el rol (leído de profiles) esté en `roles`.
 * Es solo una ayuda de navegación: la seguridad real la aplica Supabase con RLS.
 *
 * Uso: <Route element={<ProtectedRoute roles={['admin']} />}> ...rutas hijas </Route>
 */
export default function ProtectedRoute({ roles, children }) {
  const { status, role, refreshProfile, signOut } = useAuth()
  const location = useLocation()

  if (status === 'cargando') return <LoadingScreen texto="Comprobando tu sesión…" />

  if (status === 'sin-sesion') {
    return <Navigate to={PATHS.login} replace state={{ from: location.pathname }} />
  }

  if (status === 'error') {
    return (
      <section className="contenedor seccion" style={{ textAlign: 'center' }}>
        <h1>No se pudo cargar tu cuenta</h1>
        <p className="texto-tenue">Revisa tu conexión e inténtalo de nuevo.</p>
        <div style={{ display: 'flex', gap: '0.75rem', justifyContent: 'center', flexWrap: 'wrap' }}>
          <Button onClick={refreshProfile}>Reintentar</Button>
          <Button variante="contorno" onClick={signOut}>Cerrar sesión</Button>
        </div>
      </section>
    )
  }

  if (status === 'sin-perfil' || status === 'inactivo') {
    return <Navigate to={PATHS.cuentaInactiva} replace />
  }

  if (roles && !roles.includes(role)) {
    return <Navigate to={PATHS.accesoDenegado} replace state={{ from: location.pathname }} />
  }

  return children ?? <Outlet />
}
