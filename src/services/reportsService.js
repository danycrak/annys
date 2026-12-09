import { requireSupabase } from '@/lib/supabase.js'

/**
 * Informes y cierres (Fase 9). Todos los cálculos se hacen en la base de datos con las
 * funciones report_* (una sola fuente de verdad, sin el límite de 1000 filas).
 * Un vendedor solo puede pedir sus datos; el admin, uno o todos (vendedorId vacío).
 * Las fórmulas están en DOCUMENTACION_FORMULAS_FINANCIERAS.md.
 */
const db = () => requireSupabase()
const vend = (id) => id || null

/** Convierte el resumen SQL a números de JavaScript. */
export function normalizarResumen(s) {
  if (!s) return null
  const r = { ...s }
  for (const k of Object.keys(r)) {
    if (typeof r[k] === 'string' && /^-?\d+(\.\d+)?$/.test(r[k])) r[k] = Number(r[k])
  }
  return r
}

export async function getResumen({ desde, hasta, vendedorId }) {
  const { data, error } = await db().rpc('report_summary', { p_from: desde, p_to: hasta, p_seller_id: vend(vendedorId) })
  if (error) throw error
  return normalizarResumen(data)
}

export async function getSerie({ desde, hasta, vendedorId, grano = 'day' }) {
  const { data, error } = await db().rpc('report_series', {
    p_from: desde,
    p_to: hasta,
    p_seller_id: vend(vendedorId),
    p_grain: grano,
  })
  if (error) throw error
  return data.map((f) => ({
    fecha: f.bucket,
    ventas: Number(f.net_sales),
    costo: Number(f.cost_of_sales),
    ganancia: Number(f.gross_profit),
    cobrado: Number(f.collected),
    gastos: Number(f.expenses),
    numVentas: f.sales_count,
  }))
}

export async function getProductos({ desde, hasta, vendedorId, categoriaId }) {
  const { data, error } = await db().rpc('report_products', {
    p_from: desde,
    p_to: hasta,
    p_seller_id: vend(vendedorId),
    p_category_id: categoriaId || null,
  })
  if (error) throw error
  return data.map((p) => ({
    ...p,
    cost_price: Number(p.cost_price),
    sale_price: Number(p.sale_price),
    revenue: Number(p.revenue),
    cost_of_sales: Number(p.cost_of_sales),
    gross_profit: Number(p.gross_profit),
  }))
}

export async function getGastosPorCategoria({ desde, hasta, vendedorId }) {
  const { data, error } = await db().rpc('report_expenses', { p_from: desde, p_to: hasta, p_seller_id: vend(vendedorId) })
  if (error) throw error
  return data.map((g) => ({ categoria: g.category, total: Number(g.total), cantidad: g.expenses_count }))
}

/** Solo admin. */
export async function getComparativaVendedores({ desde, hasta }) {
  const { data, error } = await db().rpc('report_sellers', { p_from: desde, p_to: hasta })
  if (error) throw error
  return data.map((v) => ({
    id: v.seller_id,
    nombre: v.seller_name,
    rol: v.role,
    activo: v.active,
    ...normalizarResumen(v.summary),
  }))
}

// ---------------------------------------------------------------------------
// Análisis de productos (vistas sobre el resultado de report_products)
// ---------------------------------------------------------------------------
export const VISTAS_PRODUCTOS = {
  vendidos: { texto: 'Más vendidos', ayuda: 'Unidades netas vendidas en el periodo (descontando devoluciones).' },
  ingreso: { texto: 'Más ingreso', ayuda: 'Ventas netas del producto, con el descuento de cada venta repartido.' },
  ganancia: { texto: 'Más ganancia', ayuda: 'Ingreso neto menos el costo histórico de lo vendido.' },
  rotacion: {
    texto: 'Baja rotación',
    ayuda: 'Productos activos con stock que vendieron menos del 20 % de lo disponible (vendido ÷ (vendido + stock)).',
  },
  sinventas: { texto: 'Sin ventas', ayuda: 'Productos activos sin ninguna venta en el periodo.' },
  stockbajo: { texto: 'Stock bajo', ayuda: 'Productos activos con stock igual o menor al mínimo (stock actual).' },
  agotados: { texto: 'Agotados', ayuda: 'Productos activos con stock 0 (stock actual).' },
}

export function filtrarProductos(lista, vista) {
  const activos = lista.filter((p) => p.active)
  const orden = (campo) => [...lista].filter((p) => p.units_sold > 0).sort((a, b) => b[campo] - a[campo])
  switch (vista) {
    case 'ingreso':
      return orden('revenue')
    case 'ganancia':
      return orden('gross_profit')
    case 'rotacion':
      return activos
        .filter((p) => p.stock > 0 && p.units_sold / (p.units_sold + p.stock) < 0.2)
        .sort((a, b) => a.units_sold / (a.units_sold + a.stock) - b.units_sold / (b.units_sold + b.stock) || b.stock - a.stock)
    case 'sinventas':
      return activos.filter((p) => p.units_sold === 0).sort((a, b) => b.stock * b.cost_price - a.stock * a.cost_price)
    case 'stockbajo':
      return activos.filter((p) => p.stock > 0 && p.stock <= p.minimum_stock).sort((a, b) => a.stock - b.stock)
    case 'agotados':
      return activos.filter((p) => p.stock === 0)
    case 'vendidos':
    default:
      return orden('units_sold')
  }
}

// ---------------------------------------------------------------------------
// Cierres mensuales
// ---------------------------------------------------------------------------
export async function listCierres({ vendedorId } = {}) {
  let q = db()
    .from('monthly_closings')
    .select(
      'id, seller_id, period_start, period_end, total_sales, total_cost, gross_profit, total_expenses, net_profit, amount_collected, amount_pending, inventory_value, closed_at, closing_kind, rectifies_id, rectification_reason, superseded_by, vendedor:profiles!monthly_closings_seller_id_fkey(full_name)',
    )
    .order('period_start', { ascending: false })
    .order('closed_at', { ascending: false })
    .limit(120)
  if (vendedorId) q = q.eq('seller_id', vendedorId)
  const { data, error } = await q
  if (error) throw error
  return data
}

export async function getCierre(id) {
  const { data, error } = await db()
    .from('monthly_closings')
    .select(
      '*, vendedor:profiles!monthly_closings_seller_id_fkey(full_name), responsable:profiles!monthly_closings_closed_by_fkey(full_name)',
    )
    .eq('id', id)
    .maybeSingle()
  if (error) throw error
  return data
}

export async function previewCierre({ anio, mes, vendedorId }) {
  const { data, error } = await db().rpc('preview_month_closing', { p_year: anio, p_month: mes, p_seller_id: vend(vendedorId) })
  if (error) throw error
  return normalizarResumen(data)
}

export async function cerrarMes({ anio, mes, vendedorId }) {
  const { data, error } = await db().rpc('close_month', { p_year: anio, p_month: mes, p_seller_id: vend(vendedorId) })
  if (error) throw error
  return data
}

export async function rectificarCierre({ cierreId, motivo }) {
  const { data, error } = await db().rpc('rectify_month_closing', { p_closing_id: cierreId, p_reason: motivo })
  if (error) throw error
  return data
}

export function mensajeErrorInforme(error) {
  const t = error?.message ?? ''
  const reglas = [
    [/ya está cerrado/, 'Ese mes ya está cerrado para este vendedor.'],
    [/meses que ya terminaron/, 'Solo se pueden cerrar meses que ya terminaron.'],
    [/ya fue rectificado/, 'Ese cierre ya fue rectificado: rectifica el cierre vigente.'],
    [/10 caracteres/, 'Explica el motivo de la rectificación (al menos 10 caracteres).'],
    [/Solo el administrador/, 'Solo el administrador puede hacer esto.'],
    [/366 días/, 'El periodo máximo es de 366 días.'],
    [/posterior a la final/, 'La fecha inicial no puede ser posterior a la final.'],
    [/otro vendedor/, 'No puedes consultar datos de otro vendedor.'],
  ]
  for (const [p, texto] of reglas) if (p.test(t)) return texto
  if (error?.code === '42501') return 'No tienes permiso para esta operación.'
  return 'No se pudo completar la operación. Revisa tu conexión e inténtalo de nuevo.'
}
