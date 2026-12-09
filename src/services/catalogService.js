import { getProductImageUrl, requireSupabase } from '@/lib/supabase.js'

/**
 * Catálogo público. Solo lee las vistas catalog_products y catalog_product_images,
 * que nunca exponen el costo ni el stock exacto (solo in_stock). Muestran productos
 * activos de vendedores activos y de categorías activas. Funciona con y sin sesión.
 *
 * Fase 7: por defecto solo se listan los disponibles (in_stock); con disponibilidad = 'todos'
 * también aparecen los agotados, marcados como tales (nunca como disponibles).
 * Los inactivos no existen para el público: la vista no los devuelve.
 */

const COLUMNAS =
  'id, name, description, sale_price, featured, in_stock, category_id, category_name, seller_id, seller_name, seller_whatsapp, primary_image_path, created_at'

export const ORDENES = {
  novedades: { texto: 'Novedades', columna: 'created_at', ascendente: false },
  'precio-asc': { texto: 'Precio: menor a mayor', columna: 'sale_price', ascendente: true },
  'precio-desc': { texto: 'Precio: mayor a menor', columna: 'sale_price', ascendente: false },
  nombre: { texto: 'Nombre (A–Z)', columna: 'name', ascendente: true },
}

export const DISPONIBILIDAD = {
  disponibles: 'Solo disponibles',
  todos: 'Incluir agotados',
}

/** Convierte una fila de la vista en el formato que usan los componentes. */
export function aProductoPublico(fila) {
  return {
    id: fila.id,
    nombre: fila.name,
    descripcion: fila.description ?? '',
    precio: Number(fila.sale_price),
    destacado: fila.featured,
    disponible: fila.in_stock,
    categoriaId: fila.category_id,
    categoria: fila.category_name ?? 'Sin categoría',
    vendedorId: fila.seller_id,
    vendedor: fila.seller_name ?? 'ANNYS',
    whatsapp: fila.seller_whatsapp ?? '',
    imagen: getProductImageUrl(fila.primary_image_path),
    creado: fila.created_at,
  }
}

/**
 * Patrón para buscar el texto literalmente dentro de un filtro or() de PostgREST:
 * se escapan los comodines de LIKE y el valor va entre comillas dobles.
 */
function patronBusqueda(texto) {
  const like = texto.replace(/\*/g, '').replace(/[\\%_]/g, (c) => `\\${c}`)
  return `"*${like.replace(/["\\]/g, (c) => `\\${c}`)}*"`
}

/** Convierte un texto de precio en número ≥ 0, o null. */
export function aPrecio(valor) {
  if (valor === '' || valor == null) return null
  const n = Number(String(valor).replace(',', '.'))
  return Number.isFinite(n) && n >= 0 ? n : null
}

/**
 * Lista de productos disponibles.
 * @param {{ busqueda?: string, categoriaId?: string, vendedorId?: string, destacados?: boolean,
 *           orden?: keyof ORDENES, limite?: number, desde?: number, excluirId?: string }} opciones
 */
export async function listCatalogProducts({
  busqueda = '',
  categoriaId,
  vendedorId,
  destacados = false,
  orden = 'novedades',
  disponibilidad = 'disponibles',
  precioMin,
  precioMax,
  limite = 24,
  desde = 0,
  excluirId,
} = {}) {
  const { columna, ascendente } = ORDENES[orden] ?? ORDENES.novedades

  let query = requireSupabase()
    .from('catalog_products')
    .select(COLUMNAS, { count: 'exact' })
    .order(columna, { ascending: ascendente })
    .order('id') // desempate estable para la paginación
    .range(desde, desde + limite - 1)

  if (disponibilidad !== 'todos') query = query.eq('in_stock', true)
  const texto = busqueda.trim().slice(0, 80)
  if (texto) {
    const patron = patronBusqueda(texto)
    query = query.or(`name.ilike.${patron},description.ilike.${patron}`)
  }
  const min = aPrecio(precioMin)
  const max = aPrecio(precioMax)
  if (min !== null) query = query.gte('sale_price', min)
  if (max !== null) query = query.lte('sale_price', max)
  if (categoriaId) query = query.eq('category_id', categoriaId)
  if (vendedorId) query = query.eq('seller_id', vendedorId)
  if (destacados) query = query.eq('featured', true)
  if (excluirId) query = query.neq('id', excluirId)

  const { data, error, count } = await query
  if (error) throw error
  return { productos: data.map(aProductoPublico), total: count ?? 0 }
}

/** Un producto del catálogo, o null si no existe o no está publicado. */
export async function getCatalogProduct(id) {
  const { data, error } = await requireSupabase()
    .from('catalog_products')
    .select(COLUMNAS)
    .eq('id', id)
    .maybeSingle()
  if (error) throw error
  return data ? aProductoPublico(data) : null
}

/** Fotos públicas de un producto del catálogo (vista catalog_product_images). */
export async function listCatalogProductImages(productId) {
  const { data, error } = await requireSupabase()
    .from('catalog_product_images')
    .select('id, storage_path, is_primary, sort_order')
    .eq('product_id', productId)
    .order('is_primary', { ascending: false })
    .order('sort_order')
  if (error) throw error
  return data.map((f) => ({ id: f.id, url: getProductImageUrl(f.storage_path) })).filter((f) => f.url)
}

/**
 * Vendedores con productos publicados (vista public_seller_contacts, Fase 7):
 * nombre y categorías que ofrecen. No se pide el WhatsApp: el de cada producto ya viene en catalog_products.
 */
export async function listSellerContacts() {
  const { data, error } = await requireSupabase()
    .from('public_seller_contacts')
    .select('id, full_name, categories')
    .order('full_name')
  if (error) throw error
  return data.map((v) => ({ ...v, categories: v.categories ?? [] }))
}
