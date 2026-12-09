import { requireSupabase } from '@/lib/supabase.js'

/**
 * Categorías. Columnas reales: id, name, description, icon, active, created_at, updated_at.
 * Permisos (RLS, Fase 5):
 *  - Público y vendedoras: solo las activas. Cada vendedora además puede LEER las inactivas
 *    que usan sus propios productos (para no perder el nombre en su panel).
 *  - Solo el admin crea y edita. Nadie puede borrar: se desactivan.
 */

/** Las que el usuario actual puede ver (para filtros del panel). */
export async function listCategories() {
  const { data, error } = await requireSupabase()
    .from('categories')
    .select('id, name, description, icon, active')
    .order('name')
  if (error) throw error
  return data
}

/** Solo categorías activas: es lo que se usa en la tienda pública (aunque mire el admin). */
export async function listActiveCategories() {
  const { data, error } = await requireSupabase()
    .from('categories')
    .select('id, name, description, icon')
    .eq('active', true)
    .order('name')
  if (error) throw error
  return data
}

/** Admin: todas, con el número de productos asociados (de cualquier vendedor, activos o no). */
export async function listCategoriesAdmin() {
  const { data, error } = await requireSupabase()
    .from('categories')
    .select('id, name, description, icon, active, created_at, updated_at, productos:products(count)')
    .order('name')
  if (error) throw error
  return data.map(({ productos, ...c }) => ({ ...c, totalProductos: productos?.[0]?.count ?? 0 }))
}

const columnas = 'id, name, description, icon, active, created_at, updated_at'

/** Crea una categoría (solo admin; RLS lo exige). */
export async function createCategory({ name, description, icon }) {
  const { data, error } = await requireSupabase()
    .from('categories')
    .insert({ name, description, icon })
    .select(columnas)
    .single()
  if (error) throw error
  return data
}

/** Edita nombre, descripción e icono. Si RLS no deja, no vuelve ninguna fila y da error. */
export async function updateCategory(id, { name, description, icon }) {
  const { data, error } = await requireSupabase()
    .from('categories')
    .update({ name, description, icon })
    .eq('id', id)
    .select(columnas)
    .single()
  if (error) throw error
  return data
}

/** Activa o desactiva (desactivación lógica: los productos y su historial no se tocan). */
export async function setCategoryActive(id, active) {
  const { data, error } = await requireSupabase()
    .from('categories')
    .update({ active })
    .eq('id', id)
    .select(columnas)
    .single()
  if (error) throw error
  return data
}

/** Traduce los errores de la base a mensajes comprensibles. */
export function mensajeErrorCategoria(error) {
  if (error?.code === '23505') return 'Ya existe una categoría con ese nombre.'
  if (error?.code === '23514') return 'Algún dato no tiene el formato permitido. Revisa el nombre, la descripción y el icono.'
  if (error?.code === '42501') return 'No tienes permiso para modificar categorías.'
  if (error?.code === 'PGRST116') return 'No se pudo guardar: no tienes permiso o la categoría ya no existe.'
  return 'No se pudo guardar la categoría. Revisa tu conexión e inténtalo de nuevo.'
}
