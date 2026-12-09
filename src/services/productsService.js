import { getProductImageUrl, requireSupabase } from '@/lib/supabase.js'

/**
 * Productos del panel (Fase 6). Columnas reales de public.products.
 * Seguridad real en la base:
 *  - RLS: cada vendedora solo ve y escribe sus productos; el admin, todos.
 *  - seller_id no se puede cambiar (sin permiso de columna) y al crear debe ser el propio
 *    (RLS: seller_id = auth.uid(), salvo el admin).
 *  - stock no se edita aquí: solo con las funciones de inventario (inventoryService).
 *  - No existe borrado: se desactiva (active = false).
 */

const db = () => requireSupabase()

const COLUMNAS =
  'id, seller_id, category_id, name, description, cost_price, sale_price, stock, minimum_stock, active, featured, created_at, updated_at, categoria:categories(id, name, active), vendedor:profiles!products_seller_id_fkey(full_name), imagenes:product_images(id, storage_path, is_primary, sort_order, created_at)'

/** Fotos ordenadas: principal primero, luego por orden y fecha. */
export function ordenarFotos(imagenes) {
  return [...(imagenes ?? [])]
    .sort(
      (a, b) =>
        Number(b.is_primary) - Number(a.is_primary) ||
        a.sort_order - b.sort_order ||
        String(a.created_at).localeCompare(String(b.created_at)),
    )
    .map((f) => ({ ...f, url: getProductImageUrl(f.storage_path) }))
}

function aProducto(p) {
  return {
    id: p.id,
    sellerId: p.seller_id,
    categoryId: p.category_id ?? '',
    categoria: p.categoria ?? null,
    nombre: p.name,
    descripcion: p.description ?? '',
    costo: Number(p.cost_price ?? 0),
    precio: Number(p.sale_price ?? 0),
    stock: p.stock,
    minimo: p.minimum_stock,
    activo: p.active,
    destacado: p.featured,
    vendedor: p.vendedor?.full_name ?? '—',
    fotos: ordenarFotos(p.imagenes),
    creado: p.created_at,
    actualizado: p.updated_at,
  }
}

/** Un producto con sus fotos, o null si no existe o no hay permiso (RLS). */
export async function getProduct(id) {
  const { data, error } = await db().from('products').select(COLUMNAS).eq('id', id).maybeSingle()
  if (error) throw error
  return data ? aProducto(data) : null
}

const aFila = (d) => ({
  name: d.nombre,
  description: d.descripcion || null,
  category_id: d.categoryId || null,
  sale_price: d.precio,
  cost_price: d.costo,
  minimum_stock: d.minimo,
  active: d.activo,
  featured: d.destacado,
})

/**
 * Registra un producto. sellerId: el usuario de la sesión (o el vendedor que elija el admin).
 * La base rechaza cualquier otro seller_id. El stock inicial queda como movimiento de entrada.
 */
export async function createProduct(sellerId, datos) {
  const { data, error } = await db()
    .from('products')
    .insert({ ...aFila(datos), seller_id: sellerId, stock: datos.stockInicial })
    .select('id')
    .single()
  if (error) throw error
  return data.id
}

/** Edita los datos del producto (nunca stock ni dueño). */
export async function updateProduct(id, datos) {
  const { data, error } = await db().from('products').update(aFila(datos)).eq('id', id).select('id').single()
  if (error) throw error
  return data.id
}

/** Publica u oculta el producto (desactivación lógica). */
export async function setProductActive(id, active) {
  const { error } = await db().from('products').update({ active }).eq('id', id).select('id').single()
  if (error) throw error
}

/** Mensajes comprensibles para los errores de la base. */
export function mensajeErrorProducto(error) {
  const texto = `${error?.message ?? ''} ${error?.hint ?? ''}`
  if (/categor[ií]a.*inactiva/i.test(texto)) return 'La categoría elegida está inactiva. Elige una activa.'
  if (error?.code === '23514') return 'Algún dato no es válido. Revisa el nombre, los precios y las cantidades.'
  if (error?.code === '42501') return 'No tienes permiso para modificar este producto.'
  if (error?.code === 'PGRST116') return 'No se pudo guardar: el producto no existe o no tienes permiso.'
  if (error?.code === '23503') return 'La categoría o el vendedor elegido ya no existe.'
  return 'No se pudo guardar el producto. Revisa tu conexión e inténtalo de nuevo.'
}
