import { useState } from 'react'
import { Link } from 'react-router-dom'
import { Mail } from 'lucide-react'
import FormField from '@/components/ui/FormField.jsx'
import Button from '@/components/ui/Button.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { authErrorMessage } from '@/services/authService.js'
import { PATHS } from '@/routes/paths.js'
import AuthLayout from './AuthLayout.jsx'
import Alert from '@/components/ui/Alert.jsx'
import { validarCorreo } from './validation.js'

export default function ForgotPassword() {
  const { requestPasswordReset } = useAuth()
  const [correo, setCorreo] = useState('')
  const [error, setError] = useState(null)
  const [errorGeneral, setErrorGeneral] = useState(null)
  const [enviando, setEnviando] = useState(false)
  const [enviado, setEnviado] = useState(false)

  const enviar = async (e) => {
    e.preventDefault()
    const err = validarCorreo(correo)
    setError(err)
    setErrorGeneral(null)
    if (err) return
    setEnviando(true)
    try {
      await requestPasswordReset(correo)
      setEnviado(true)
    } catch (error) {
      // Límite de envíos o red: se informa. Nunca se dice si el correo existe o no.
      setErrorGeneral(authErrorMessage(error))
    } finally {
      setEnviando(false)
    }
  }

  return (
    <AuthLayout
      titulo="Recuperar contraseña"
      subtitulo="Te enviaremos un enlace para crear una nueva contraseña."
      pie={<Link to={PATHS.login}>← Volver a iniciar sesión</Link>}
    >
      {enviado ? (
        <Alert tipo="exito">
          Si el correo está registrado, recibirás un enlace en unos minutos. Revisa también la carpeta de
          spam. El enlace vence pronto y solo sirve una vez.
        </Alert>
      ) : (
        <form className="acceso__formulario" onSubmit={enviar} noValidate>
          {errorGeneral && <Alert tipo="error">{errorGeneral}</Alert>}
          <FormField
            etiqueta="Correo electrónico"
            type="email"
            autoComplete="email"
            inputMode="email"
            value={correo}
            onChange={(e) => setCorreo(e.target.value)}
            error={error}
            disabled={enviando}
            autoFocus
          />
          <Button type="submit" icono={Mail} disabled={enviando} className="acceso__boton">
            {enviando ? 'Enviando…' : 'Enviar enlace'}
          </Button>
        </form>
      )}
    </AuthLayout>
  )
}
