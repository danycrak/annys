import { useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { KeyRound } from 'lucide-react'
import Button from '@/components/ui/Button.jsx'
import LoadingScreen from '@/components/auth/LoadingScreen.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { authErrorMessage } from '@/services/authService.js'
import { PATHS } from '@/routes/paths.js'
import AuthLayout from './AuthLayout.jsx'
import Alert from '@/components/ui/Alert.jsx'
import PasswordField from './PasswordField.jsx'
import { validarNuevaPassword } from './validation.js'

/** Lee el error que Supabase deja en la URL cuando el enlace venció o ya se usó. */
function errorDelEnlace() {
  const texto = `${window.location.hash.replace(/^#/, '')}&${window.location.search.replace(/^\?/, '')}`
  const p = new URLSearchParams(texto)
  return p.get('error_code') || p.get('error') ? 'El enlace ya no es válido o venció. Solicita uno nuevo.' : null
}

export default function ResetPassword() {
  const { session, status, updatePassword, signOut } = useAuth()
  const navigate = useNavigate()
  const [errorEnlace] = useState(errorDelEnlace)
  const [password, setPassword] = useState('')
  const [confirmacion, setConfirmacion] = useState('')
  const [errores, setErrores] = useState({})
  const [errorGeneral, setErrorGeneral] = useState(null)
  const [enviando, setEnviando] = useState(false)

  if (status === 'cargando' && !enviando) return <LoadingScreen texto="Verificando el enlace…" />

  const pie = <Link to={PATHS.login}>← Volver a iniciar sesión</Link>

  // Sin sesión de recuperación (o de usuario) no se puede cambiar la contraseña.
  if (errorEnlace || !session) {
    return (
      <AuthLayout titulo="Restablecer contraseña" pie={pie}>
        <Alert tipo="error">{errorEnlace ?? 'Abre esta página desde el enlace que te llegó por correo.'}</Alert>
        <Link className="boton boton--contorno acceso__boton" to={PATHS.recuperarPassword}>
          Solicitar un enlace nuevo
        </Link>
      </AuthLayout>
    )
  }

  const enviar = async (e) => {
    e.preventDefault()
    const nuevos = {
      password: validarNuevaPassword(password),
      confirmacion: confirmacion === password ? null : 'Las contraseñas no coinciden.',
    }
    setErrores(nuevos)
    setErrorGeneral(null)
    if (nuevos.password || nuevos.confirmacion) return
    setEnviando(true)
    try {
      await updatePassword(password)
      await signOut()
      navigate(PATHS.login, {
        replace: true,
        state: { aviso: 'Contraseña actualizada. Inicia sesión con la nueva contraseña.' },
      })
    } catch (error) {
      setErrorGeneral(authErrorMessage(error))
      setEnviando(false)
    }
  }

  return (
    <AuthLayout titulo="Nueva contraseña" subtitulo="Escribe tu nueva contraseña dos veces." pie={pie}>
      {errorGeneral && <Alert tipo="error">{errorGeneral}</Alert>}
      <form className="acceso__formulario" onSubmit={enviar} noValidate>
        <PasswordField
          etiqueta="Nueva contraseña"
          autoComplete="new-password"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          error={errores.password}
          ayuda="Mínimo 8 caracteres, con letras y números."
          disabled={enviando}
          autoFocus
        />
        <PasswordField
          etiqueta="Repite la contraseña"
          autoComplete="new-password"
          value={confirmacion}
          onChange={(e) => setConfirmacion(e.target.value)}
          error={errores.confirmacion}
          disabled={enviando}
        />
        <Button type="submit" icono={KeyRound} disabled={enviando} className="acceso__boton">
          {enviando ? 'Guardando…' : 'Guardar contraseña'}
        </Button>
      </form>
    </AuthLayout>
  )
}
