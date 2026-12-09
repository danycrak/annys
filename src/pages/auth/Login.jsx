import { useState } from 'react'
import { Link, Navigate, useLocation } from 'react-router-dom'
import { LogIn } from 'lucide-react'
import FormField from '@/components/ui/FormField.jsx'
import Button from '@/components/ui/Button.jsx'
import LoadingScreen from '@/components/auth/LoadingScreen.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { authErrorMessage } from '@/services/authService.js'
import { supabaseConfigurado } from '@/lib/supabase.js'
import { PATHS, panelPorRol } from '@/routes/paths.js'
import AuthLayout from './AuthLayout.jsx'
import Alert from '@/components/ui/Alert.jsx'
import PasswordField from './PasswordField.jsx'
import { validarCorreo } from './validation.js'

/** Destino tras iniciar sesión: la ruta que quería abrir (si su rol la permite) o su panel. */
function destino(from, role) {
  const privadas = [PATHS.admin, PATHS.seller, PATHS.perfil]
  if (!from || !privadas.some((p) => from === p || from.startsWith(`${p}/`))) return panelPorRol(role)
  if ((from === PATHS.admin || from.startsWith(`${PATHS.admin}/`)) && role !== 'admin') return panelPorRol(role)
  return from
}

export default function Login() {
  const { status, role, signIn } = useAuth()
  const location = useLocation()
  const [correo, setCorreo] = useState('')
  const [password, setPassword] = useState('')
  const [errores, setErrores] = useState({})
  const [errorGeneral, setErrorGeneral] = useState(null)
  const [enviando, setEnviando] = useState(false)

  const aviso = location.state?.aviso

  // Ya conectado: directo a su panel (o a la ruta que intentaba abrir).
  if (status === 'activo') return <Navigate to={destino(location.state?.from, role)} replace />
  if (status === 'sin-perfil' || status === 'inactivo') return <Navigate to={PATHS.cuentaInactiva} replace />
  if (status === 'cargando' && !enviando) return <LoadingScreen texto="Comprobando tu sesión…" />

  const enviar = async (e) => {
    e.preventDefault()
    const nuevos = {
      correo: validarCorreo(correo),
      password: password ? null : 'Escribe tu contraseña.',
    }
    setErrores(nuevos)
    setErrorGeneral(null)
    if (nuevos.correo || nuevos.password) return

    setEnviando(true)
    try {
      await signIn(correo, password)
      // La redirección la hace el render cuando el perfil termina de cargar.
    } catch (error) {
      setErrorGeneral(authErrorMessage(error))
      setPassword('')
    } finally {
      setEnviando(false)
    }
  }

  return (
    <AuthLayout
      titulo="Iniciar sesión"
      subtitulo="Acceso para el equipo de ANNYS."
      pie={<Link to={PATHS.inicio}>← Volver a la tienda</Link>}
    >
      {!supabaseConfigurado && (
        <Alert tipo="error">La aplicación no está conectada a Supabase (falta .env.local).</Alert>
      )}
      {aviso && <Alert tipo="exito">{aviso}</Alert>}
      {errorGeneral && <Alert tipo="error">{errorGeneral}</Alert>}

      <form className="acceso__formulario" onSubmit={enviar} noValidate>
        <FormField
          etiqueta="Correo electrónico"
          type="email"
          name="email"
          autoComplete="username"
          inputMode="email"
          value={correo}
          onChange={(e) => setCorreo(e.target.value)}
          error={errores.correo}
          disabled={enviando}
          autoFocus
        />
        <PasswordField
          etiqueta="Contraseña"
          name="password"
          autoComplete="current-password"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          error={errores.password}
          disabled={enviando}
        />
        <div className="acceso__enlace-derecha">
          <Link to={PATHS.recuperarPassword}>¿Olvidaste tu contraseña?</Link>
        </div>
        <Button type="submit" icono={LogIn} disabled={enviando || !supabaseConfigurado} className="acceso__boton">
          {enviando ? 'Ingresando…' : 'Iniciar sesión'}
        </Button>
      </form>
    </AuthLayout>
  )
}
