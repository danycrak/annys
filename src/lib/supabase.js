import { createClient } from '@supabase/supabase-js'
import { ENV, supabaseConfigurado } from '@/config/env.js'

/**
 * Cliente único de Supabase para toda la aplicación.
 * Usa SOLO la clave pública (anon / publishable). La seguridad real está en la
 * base de datos (RLS). La clave service_role nunca debe estar en el frontend.
 *
 * Si faltan las variables de entorno, exporta null y la app sigue funcionando
 * en modo sin conexión (útil antes de configurar .env.local).
 */
export const supabase = supabaseConfigurado
  ? createClient(ENV.supabaseUrl, ENV.supabaseAnonKey, {
      auth: {
        persistSession: true,
        autoRefreshToken: true,
        detectSessionInUrl: true,
      },
    })
  : null

export { supabaseConfigurado }

/** Lanza un error claro si se intenta usar Supabase sin configurar. */
export function requireSupabase() {
  if (!supabase) {
    throw new Error(
      'Supabase no está configurado. Crea .env.local con VITE_SUPABASE_URL y VITE_SUPABASE_ANON_KEY y reinicia "npm run dev".',
    )
  }
  return supabase
}

/** Nombre del bucket de imágenes de productos. */
export const PRODUCT_IMAGES_BUCKET = 'product-images'

/** URL pública de una imagen guardada en Storage (o null). */
export function getProductImageUrl(storagePath) {
  if (!supabase || !storagePath) return null
  return supabase.storage.from(PRODUCT_IMAGES_BUCKET).getPublicUrl(storagePath).data.publicUrl
}
