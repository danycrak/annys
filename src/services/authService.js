import { requireSupabase, supabase } from '@/lib/supabase.js'
import { PATHS } from '@/routes/paths.js'

/**
 * Autenticación con Supabase Auth. La sesión la guarda y renueva supabase-js
 * (persistSession + autoRefreshToken en src/lib/supabase.js): aquí nunca se
 * guardan contraseñas ni tokens a mano.
 */

export async function getSession() {
  if (!supabase) return null
  const { data, error } = await supabase.auth.getSession()
  if (error) throw error
  return data.session
}

/** Suscribe a cambios de sesión. Devuelve la función para cancelar la suscripción. */
export function onAuthStateChange(callback) {
  if (!supabase) return () => {}
  const { data } = supabase.auth.onAuthStateChange(callback)
  return () => data.subscription.unsubscribe()
}

export async function signIn(email, password) {
  const { data, error } = await requireSupabase().auth.signInWithPassword({
    email: email.trim().toLowerCase(),
    password,
  })
  if (error) throw error
  return data.session
}

export async function signOut() {
  if (!supabase) return
  // scope 'local': cierra la sesión en este navegador.
  const { error } = await supabase.auth.signOut({ scope: 'local' })
  if (error) throw error
}

/** Envía el correo de recuperación. El enlace vuelve a /restablecer-password. */
export async function requestPasswordReset(email) {
  const { error } = await requireSupabase().auth.resetPasswordForEmail(email.trim().toLowerCase(), {
    redirectTo: `${window.location.origin}${PATHS.restablecerPassword}`,
  })
  if (error) throw error
}

/** Cambia la contraseña del usuario de la sesión actual (o de la sesión de recuperación). */
export async function updatePassword(password) {
  const { error } = await requireSupabase().auth.updateUser({ password })
  if (error) throw error
}

/**
 * Traduce errores de Supabase Auth a mensajes claros y sin datos sensibles.
 * Nunca se muestra el mensaje técnico original al usuario.
 */
export function authErrorMessage(error) {
  const code = error?.code ?? ''
  const status = error?.status
  const msg = (error?.message ?? '').toLowerCase()

  if (code === 'invalid_credentials' || msg.includes('invalid login credentials')) {
    return 'Correo o contraseña incorrectos.'
  }
  if (code === 'email_not_confirmed') return 'Tu correo aún no está confirmado. Consulta al administrador.'
  if (code === 'user_banned') return 'Tu cuenta está bloqueada. Consulta al administrador.'
  if (code === 'over_request_rate_limit' || code === 'over_email_send_rate_limit' || status === 429) {
    return 'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.'
  }
  if (code === 'same_password') return 'La nueva contraseña debe ser distinta de la anterior.'
  if (code === 'weak_password') return 'La contraseña es demasiado débil. Usa al menos 8 caracteres con letras y números.'
  if (code === 'session_not_found' || code === 'session_expired' || code === 'refresh_token_not_found') {
    return 'Tu sesión venció. Vuelve a iniciar sesión.'
  }
  if (msg.includes('failed to fetch') || msg.includes('network') || error?.name === 'AuthRetryableFetchError') {
    return 'No se pudo conectar. Revisa tu internet e inténtalo de nuevo.'
  }
  if (msg.includes('supabase no está configurado')) {
    return 'La aplicación no está conectada a Supabase (falta .env.local).'
  }
  return 'No se pudo completar la operación. Inténtalo de nuevo.'
}
