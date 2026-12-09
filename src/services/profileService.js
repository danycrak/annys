import { requireSupabase } from '@/lib/supabase.js'

const COLUMNAS = 'id, full_name, email, phone, whatsapp_number, role, active, created_at, updated_at'

/**
 * Perfil del usuario de la sesión. Lo filtra RLS: cada usuario solo puede leer
 * el suyo (el admin, todos). El rol SIEMPRE se toma de aquí, nunca del navegador.
 * Devuelve null si no existe perfil.
 */
export async function getMyProfile(userId) {
  const { data, error } = await requireSupabase()
    .from('profiles')
    .select(COLUMNAS)
    .eq('id', userId)
    .maybeSingle()
  if (error) throw error
  return data
}

/**
 * Actualiza SOLO los datos personales permitidos. La base de datos además impide
 * cambiar rol, estado o correo (permisos por columna + trigger protect_profile_fields).
 */
export async function updateMyProfile(userId, { fullName, phone, whatsappNumber }) {
  const cambios = {
    full_name: fullName.trim(),
    phone: phone?.trim() ? phone.trim() : null,
    whatsapp_number: whatsappNumber?.trim() ? whatsappNumber.trim() : null,
  }
  const { data, error } = await requireSupabase()
    .from('profiles')
    .update(cambios)
    .eq('id', userId)
    .select(COLUMNAS)
    .single()
  if (error) throw error
  return data
}
