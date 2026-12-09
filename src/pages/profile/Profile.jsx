import { useState } from 'react'
import { KeyRound, Save } from 'lucide-react'
import FormField from '@/components/ui/FormField.jsx'
import Button from '@/components/ui/Button.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { updateMyProfile } from '@/services/profileService.js'
import { formatearWhatsApp, normalizarWhatsApp } from '@/utils/whatsapp.js'
import { authErrorMessage } from '@/services/authService.js'
import Alert from '@/components/ui/Alert.jsx'
import PasswordField from '@/pages/auth/PasswordField.jsx'
import { validarNuevaPassword } from '@/pages/auth/validation.js'
import '@/pages/auth/AuthPages.css'
import './Profile.css'

const NOMBRE_ROL = { admin: 'Administrador', seller: 'Vendedor' }
const SOLO_DIGITOS = /^[0-9]{8,15}$/

function validar({ fullName, phone, whatsappNumber }) {
  const e = {}
  if (!fullName.trim()) e.fullName = 'Escribe tu nombre.'
  else if (fullName.trim().length > 120) e.fullName = 'Máximo 120 caracteres.'
  if (phone.trim() && !SOLO_DIGITOS.test(phone.trim())) e.phone = 'Solo números, de 8 a 15 dígitos.'
  if (whatsappNumber.trim() && !normalizarWhatsApp(whatsappNumber)) {
    e.whatsappNumber = 'Número no válido para WhatsApp. Ej.: 0991234567 o 593991234567.'
  }
  return e
}

/** Mensaje claro para errores de la base de datos al guardar el perfil. */
function mensajeGuardar(error) {
  if (error?.code === '23514') return 'Algún dato no tiene el formato correcto.'
  if (error?.code === '42501') return 'No tienes permiso para cambiar ese dato.'
  return 'No se pudieron guardar los cambios. Inténtalo de nuevo.'
}

export default function Profile() {
  const { profile, user, setProfile, updatePassword } = useAuth()
  const [form, setForm] = useState({
    fullName: profile.full_name ?? '',
    phone: profile.phone ?? '',
    whatsappNumber: profile.whatsapp_number ?? '',
  })
  const [errores, setErrores] = useState({})
  const [estado, setEstado] = useState(null) // { tipo, texto }
  const [guardando, setGuardando] = useState(false)

  const [pass, setPass] = useState({ nueva: '', repetir: '' })
  const [erroresPass, setErroresPass] = useState({})
  const [estadoPass, setEstadoPass] = useState(null)
  const [guardandoPass, setGuardandoPass] = useState(false)

  const cambiar = (campo) => (e) => {
    setForm((f) => ({ ...f, [campo]: e.target.value }))
    setErrores((x) => (x[campo] ? { ...x, [campo]: undefined } : x))
  }

  const guardar = async (e) => {
    e.preventDefault()
    const nuevos = validar(form)
    setErrores(nuevos)
    setEstado(null)
    if (Object.keys(nuevos).length) return
    setGuardando(true)
    try {
      // El WhatsApp se guarda siempre en formato internacional (593…) para que el botón del catálogo funcione.
      const actualizado = await updateMyProfile(profile.id, {
        ...form,
        whatsappNumber: form.whatsappNumber.trim() ? normalizarWhatsApp(form.whatsappNumber) : '',
      })
      setProfile(actualizado)
      setEstado({ tipo: 'exito', texto: 'Datos guardados.' })
    } catch (error) {
      setEstado({ tipo: 'error', texto: mensajeGuardar(error) })
    } finally {
      setGuardando(false)
    }
  }

  const cambiarPassword = async (e) => {
    e.preventDefault()
    const nuevos = {
      nueva: validarNuevaPassword(pass.nueva),
      repetir: pass.repetir === pass.nueva ? null : 'Las contraseñas no coinciden.',
    }
    setErroresPass(nuevos)
    setEstadoPass(null)
    if (nuevos.nueva || nuevos.repetir) return
    setGuardandoPass(true)
    try {
      await updatePassword(pass.nueva)
      setPass({ nueva: '', repetir: '' })
      setEstadoPass({ tipo: 'exito', texto: 'Contraseña actualizada.' })
    } catch (error) {
      setEstadoPass({ tipo: 'error', texto: authErrorMessage(error) })
    } finally {
      setGuardandoPass(false)
    }
  }

  return (
    <section className="perfil">
      <PageHeader
        titulo="Mi perfil"
        descripcion="Tus datos de contacto se usan en el botón de WhatsApp de tus productos."
      />

      <div className="perfil__grilla">
        <article className="perfil__tarjeta">
          <h2>Cuenta</h2>
          <dl className="perfil__datos">
            <div>
              <dt>Correo electrónico</dt>
              <dd>{profile.email ?? user?.email}</dd>
            </div>
            <div>
              <dt>Rol</dt>
              <dd>{NOMBRE_ROL[profile.role] ?? profile.role}</dd>
            </div>
            <div>
              <dt>Estado de la cuenta</dt>
              <dd className={profile.active ? 'perfil__activo' : 'perfil__inactivo'}>
                {profile.active ? 'Activa' : 'Inactiva'}
              </dd>
            </div>
          </dl>
          <p className="perfil__nota">El correo y el rol solo los cambia el administrador.</p>
        </article>

        <article className="perfil__tarjeta">
          <h2>Datos personales</h2>
          {estado && <Alert tipo={estado.tipo}>{estado.texto}</Alert>}
          <form className="acceso__formulario" onSubmit={guardar} noValidate>
            <FormField
              etiqueta="Nombre completo"
              value={form.fullName}
              onChange={cambiar('fullName')}
              error={errores.fullName}
              maxLength={120}
              autoComplete="name"
              disabled={guardando}
            />
            <FormField
              etiqueta="Teléfono"
              value={form.phone}
              onChange={cambiar('phone')}
              error={errores.phone}
              ayuda="Opcional. Solo números."
              inputMode="numeric"
              autoComplete="tel"
              maxLength={15}
              disabled={guardando}
            />
            <FormField
              etiqueta="WhatsApp"
              value={form.whatsappNumber}
              onChange={cambiar('whatsappNumber')}
              error={errores.whatsappNumber}
              ayuda={
                normalizarWhatsApp(form.whatsappNumber)
                  ? `Los clientes te escribirán al ${formatearWhatsApp(form.whatsappNumber)}.`
                  : 'Tu celular, por ejemplo 0991234567. Se guarda con el código de Ecuador (593).'
              }
              inputMode="tel"
              maxLength={20}
              disabled={guardando}
            />
            <Button type="submit" icono={Save} disabled={guardando} className="acceso__boton">
              {guardando ? 'Guardando…' : 'Guardar cambios'}
            </Button>
          </form>
        </article>

        <article className="perfil__tarjeta">
          <h2>Cambiar contraseña</h2>
          {estadoPass && <Alert tipo={estadoPass.tipo}>{estadoPass.texto}</Alert>}
          <form className="acceso__formulario" onSubmit={cambiarPassword} noValidate>
            <PasswordField
              etiqueta="Nueva contraseña"
              autoComplete="new-password"
              value={pass.nueva}
              onChange={(e) => setPass((p) => ({ ...p, nueva: e.target.value }))}
              error={erroresPass.nueva}
              ayuda="Mínimo 8 caracteres, con letras y números."
              disabled={guardandoPass}
            />
            <PasswordField
              etiqueta="Repite la contraseña"
              autoComplete="new-password"
              value={pass.repetir}
              onChange={(e) => setPass((p) => ({ ...p, repetir: e.target.value }))}
              error={erroresPass.repetir}
              disabled={guardandoPass}
            />
            <Button type="submit" variante="secundario" icono={KeyRound} disabled={guardandoPass} className="acceso__boton">
              {guardandoPass ? 'Guardando…' : 'Cambiar contraseña'}
            </Button>
          </form>
        </article>
      </div>
    </section>
  )
}
