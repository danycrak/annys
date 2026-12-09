// Lectura centralizada de variables de entorno (Vite solo expone las que empiezan con VITE_).
// Los valores reales van en .env.local (ver .env.example). Nunca en el código.
export const ENV = {
  supabaseUrl: import.meta.env.VITE_SUPABASE_URL ?? '',
  supabaseAnonKey: import.meta.env.VITE_SUPABASE_ANON_KEY ?? '',
  modo: import.meta.env.MODE,
}

// Considera "no configurado" si faltan valores o siguen los de ejemplo de .env.example.
const esEjemplo = (v) => !v || v.includes('TU-PROYECTO') || v.startsWith('tu-clave')

export const supabaseConfigurado = !esEjemplo(ENV.supabaseUrl) && !esEjemplo(ENV.supabaseAnonKey)
