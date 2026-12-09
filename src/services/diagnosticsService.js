import { supabase, supabaseConfigurado } from '@/lib/supabase.js'

/**
 * Comprobaciones de conexión que se pueden hacer sin iniciar sesión.
 * Cada resultado: { id, nombre, estado: 'ok' | 'error' | 'omitido', detalle }
 */
export async function runConnectionDiagnostics() {
  const resultados = []
  const agregar = (id, nombre, estado, detalle) => resultados.push({ id, nombre, estado, detalle })

  if (!supabaseConfigurado) {
    agregar('env', 'Variables de entorno', 'error',
      'Falta VITE_SUPABASE_URL o VITE_SUPABASE_ANON_KEY en .env.local')
    return resultados
  }
  agregar('env', 'Variables de entorno', 'ok', 'VITE_SUPABASE_URL y VITE_SUPABASE_ANON_KEY presentes')

  // 1. Lectura pública de categorías
  const cat = await supabase.from('categories').select('name', { count: 'exact' })
  if (cat.error) {
    agregar('categorias', 'Leer categorías (público)', 'error', cat.error.message)
  } else {
    agregar('categorias', 'Leer categorías (público)', cat.count >= 3 ? 'ok' : 'error',
      `${cat.count} categorías activas: ${cat.data.map((c) => c.name).join(', ') || 'ninguna'}`)
  }

  // 2. Lectura del catálogo público
  const catalogo = await supabase.from('catalog_products').select('id', { count: 'exact', head: true })
  agregar('catalogo', 'Leer catálogo público', catalogo.error ? 'error' : 'ok',
    catalogo.error ? catalogo.error.message : `${catalogo.count ?? 0} productos publicados`)

  // 3. Contactos públicos de vendedores
  const contactos = await supabase.from('public_seller_contacts').select('id', { count: 'exact', head: true })
  agregar('contactos', 'Leer contactos de vendedores (público)', contactos.error ? 'error' : 'ok',
    contactos.error ? contactos.error.message : `${contactos.count ?? 0} vendedores activos`)

  // 4. Las tablas privadas deben estar BLOQUEADAS para el público
  // (products no está aquí: el público puede leer sus columnas públicas, nunca cost_price)
  const costo = await supabase.from('products').select('cost_price').limit(1)
  agregar('privada-costos', 'Costos de productos protegidos', costo.error ? 'ok' : 'error',
    costo.error ? `Acceso denegado (correcto): ${costo.error.message}` : '¡Se pudo leer cost_price!')

  const privadas = ['profiles', 'sales', 'sale_items', 'expenses', 'monthly_closings', 'inventory_movements', 'audit_logs']
  for (const tabla of privadas) {
    const r = await supabase.from(tabla).select('*').limit(1)
    const bloqueada = Boolean(r.error) || (Array.isArray(r.data) && r.data.length === 0)
    agregar(`privada-${tabla}`, `Tabla privada "${tabla}" protegida`, bloqueada ? 'ok' : 'error',
      r.error ? `Acceso denegado (correcto): ${r.error.message}` :
        bloqueada ? 'Sin filas visibles (correcto)' : '¡Se pudieron leer datos privados!')
  }

  // 5. Storage
  const url = supabase.storage.from('product-images').getPublicUrl('prueba.webp').data.publicUrl
  agregar('storage', 'Bucket product-images', url ? 'ok' : 'error',
    'URL pública generada; la existencia del bucket la confirma la prueba SQL A07')

  return resultados
}
