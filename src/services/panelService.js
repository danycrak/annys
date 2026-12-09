import { getProductImageUrl, requireSupabase } from '@/lib/supabase.js'
import { periodoMes } from '@/utils/fechas.js'

/**
 * Lecturas del área privada (solo lectura en la Fase 4).
 * RLS decide qué filas llegan: el admin ve todo; cada vendedor, solo lo suyo.
 * `vendedorId` limita a un vendedor (filtro del admin o "Mi tienda" de Daniel).
 *
 * Nota: Supabase devuelve como máximo 1000 filas por consulta (configuración por defecto).
 * Por eso los totales financieros se calculan en SQL (report_summary, Fase 9).
 */

const db = () => requireSupabase()
const porVendedor = (q, vendedorId) => (vendedorId ? q.eq('seller_id', vendedorId) : q)
const num = (v) => Number(v ?? 0)

/** Vendedores para el filtro del admin (perfiles con rol seller o admin). */
export async function listSellers() {
  const { data, error } = await db()
    .from('profiles')
    .select('id, full_name, role, active')
    .in('role', ['seller', 'admin'])
    .order('full_name')
  if (error) throw error
  return data
}

/** Equipo completo (solo admin; RLS no deja a un vendedor ver otros perfiles). */
export async function listTeam() {
  const { data, error } = await db()
    .from('profiles')
    .select('id, full_name, email, phone, whatsapp_number, role, active, created_at')
    .order('full_name')
  if (error) throw error
  return data
}

function primeraImagen(imagenes) {
  const ordenadas = [...(imagenes ?? [])].sort(
    (a, b) => Number(b.is_primary) - Number(a.is_primary) || a.sort_order - b.sort_order,
  )
  return getProductImageUrl(ordenadas[0]?.storage_path)
}

/**
 * Productos del panel (incluye costo: solo lo ven el dueño y el admin por RLS).
 * estado: 'todos' | 'activos' | 'inactivos' | 'stock-bajo' | 'agotados'
 */
export async function listPanelProducts({ vendedorId, busqueda = '', categoriaId, estado = 'todos' } = {}) {
  let q = db()
    .from('products')
    .select(
      'id, name, sale_price, cost_price, stock, minimum_stock, active, featured, category_id, seller_id, created_at, categoria:categories(name, active), vendedor:profiles!products_seller_id_fkey(full_name), imagenes:product_images(storage_path, is_primary, sort_order)',
    )
    .order('name')
  q = porVendedor(q, vendedorId)
  if (busqueda.trim()) q = q.ilike('name', `%${busqueda.trim().replace(/[\\%_]/g, (c) => `\\${c}`)}%`)
  if (categoriaId) q = q.eq('category_id', categoriaId)
  if (estado === 'activos') q = q.eq('active', true)
  if (estado === 'inactivos') q = q.eq('active', false)
  if (estado === 'agotados') q = q.eq('stock', 0)

  const { data, error } = await q
  if (error) throw error
  const productos = data.map((p) => ({
    id: p.id,
    nombre: p.name,
    precio: num(p.sale_price),
    costo: num(p.cost_price),
    stock: p.stock,
    minimo: p.minimum_stock,
    activo: p.active,
    destacado: p.featured,
    categoria: p.categoria ? `${p.categoria.name}${p.categoria.active ? '' : ' (inactiva)'}` : 'Sin categoría',
    vendedorId: p.seller_id,
    vendedor: p.vendedor?.full_name ?? '—',
    imagen: primeraImagen(p.imagenes),
    creado: p.created_at,
    stockBajo: p.stock <= p.minimum_stock,
  }))
  // PostgREST no compara dos columnas: el filtro de stock bajo se aplica aquí.
  return estado === 'stock-bajo' ? productos.filter((p) => p.activo && p.stockBajo) : productos
}

export const TIPOS_MOVIMIENTO = {
  entry: { texto: 'Entrada', tono: 'exito' },
  exit: { texto: 'Salida', tono: 'aviso' },
  adjustment: { texto: 'Ajuste', tono: 'info' },
  sale: { texto: 'Venta', tono: 'marca' },
  return: { texto: 'Devolución', tono: 'neutro' },
}

/** Últimos movimientos de inventario. */
export async function listInventoryMovements({ vendedorId, tipo, limite = 50 } = {}) {
  let q = db()
    .from('inventory_movements')
    .select(
      'id, movement_type, quantity, previous_stock, new_stock, description, created_at, seller_id, producto:products(name), vendedor:profiles!inventory_movements_seller_id_fkey(full_name)',
    )
    .order('created_at', { ascending: false })
    .limit(limite)
  q = porVendedor(q, vendedorId)
  if (tipo) q = q.eq('movement_type', tipo)
  const { data, error } = await q
  if (error) throw error
  return data
}

export const ESTADOS_VENTA = {
  completed: { texto: 'Completada', tono: 'exito' },
  returned: { texto: 'Devuelta', tono: 'neutro' },
  cancelled: { texto: 'Anulada', tono: 'neutro' },
}

/** Gastos de un mes. */
export async function listExpenses({ vendedorId, anio, mes } = {}) {
  const { desdeFecha, hastaFecha } = periodoMes(anio, mes)
  let q = db()
    .from('expenses')
    .select(
      'id, description, expense_category, amount, expense_date, payment_method, notes, seller_id, vendedor:profiles!expenses_seller_id_fkey(full_name)',
    )
    .gte('expense_date', desdeFecha)
    .lt('expense_date', hastaFecha)
    .order('expense_date', { ascending: false })
  q = porVendedor(q, vendedorId)
  const { data, error } = await q
  if (error) throw error
  return data.map((g) => ({ ...g, amount: num(g.amount) }))
}

/** Vendedores (ids) que ya cerraron el mes que empieza en desdeFecha ('AAAA-MM-01'). RLS limita a lo propio. */
export async function mesesCerrados({ desdeFecha }) {
  const { data, error } = await db()
    .from('monthly_closings')
    .select('seller_id')
    .lte('period_start', desdeFecha)
    .gte('period_end', desdeFecha)
  if (error) throw error
  return new Set(data.map((c) => c.seller_id))
}

/** Cierres mensuales registrados. */
export async function listMonthlyClosings({ vendedorId } = {}) {
  let q = db()
    .from('monthly_closings')
    .select('id, seller_id, period_start, period_end, total_sales, gross_profit, total_expenses, net_profit, closed_at, vendedor:profiles!monthly_closings_seller_id_fkey(full_name)')
    .order('period_start', { ascending: false })
    .limit(24)
  q = porVendedor(q, vendedorId)
  const { data, error } = await q
  if (error) throw error
  return data
}

const vacio = () => ({
  ventas: 0,
  numVentas: 0,
  devoluciones: 0,
  costoVendido: 0,
  unidadesVendidas: 0,
  porCobrar: 0,
  gastos: 0,
  cobrado: 0,
  productos: 0,
  productosActivos: 0,
  unidadesStock: 0,
  valorInventario: 0,
  stockBajo: [],
})

/** Pasa un resumen de report_summary (Fase 9) a la forma que usan los paneles. */
function desdeResumen(r, s) {
  r.ventas = num(s.net_sales)
  r.numVentas = num(s.completed_count)
  r.devoluciones = num(s.returned_count)
  r.costoVendido = num(s.cost_of_sales)
  r.unidadesVendidas = num(s.units_sold)
  r.porCobrar = num(s.pending_period)
  r.gastos = num(s.expenses)
  r.cobrado = num(s.collected)
  return r
}

function cerrar(r) {
  r.gananciaBruta = r.ventas - r.costoVendido
  r.gananciaNeta = r.gananciaBruta - r.gastos
  r.margen = r.ventas > 0 ? r.gananciaBruta / r.ventas : null
  r.stockBajo.sort((a, b) => a.stock - b.stock)
  return r
}

/**
 * Resumen de un mes para los paneles de inicio. Las cifras de ventas, costo, gastos,
 * cobrado y saldo salen de la función SQL report_summary (Fase 9: misma fórmula que
 * informes y cierres). El inventario es el actual (hoy).
 * desglose: true (solo admin) añade el resumen de cada vendedor con report_sellers.
 */
export async function getResumenMes({ vendedorId, anio, mes, desglose = false }) {
  const { desdeFecha, hastaFecha } = periodoMes(anio, mes)
  const desde = desdeFecha
  const [ha, hm, hd] = hastaFecha.split('-').map(Number)
  const ultimo = new Date(Date.UTC(ha, hm - 1, hd - 1))
  const hasta = ultimo.toISOString().slice(0, 10)

  const productosQ = porVendedor(
    db().from('products').select('id, name, seller_id, stock, minimum_stock, cost_price, active'),
    vendedorId,
  )
  const [resumen, porVend, productos] = await Promise.all([
    db().rpc('report_summary', { p_from: desde, p_to: hasta, p_seller_id: vendedorId || null }),
    desglose && !vendedorId ? db().rpc('report_sellers', { p_from: desde, p_to: hasta }) : Promise.resolve({ data: [] }),
    productosQ,
  ])
  const error = resumen.error || porVend.error || productos.error
  if (error) throw error

  const total = desdeResumen(vacio(), resumen.data)
  const detalle = new Map()
  for (const v of porVend.data ?? []) detalle.set(v.seller_id, desdeResumen(vacio(), v.summary))
  const de = (id) => {
    if (!detalle.has(id)) detalle.set(id, vacio())
    return detalle.get(id)
  }
  for (const p of productos.data) {
    for (const r of [total, de(p.seller_id)]) {
      r.productos += 1
      if (!p.active) continue
      r.productosActivos += 1
      r.unidadesStock += p.stock
      r.valorInventario += p.stock * num(p.cost_price)
      if (p.stock <= p.minimum_stock) {
        r.stockBajo.push({ id: p.id, nombre: p.name, stock: p.stock, minimo: p.minimum_stock, vendedorId: p.seller_id })
      }
    }
  }

  cerrar(total)
  for (const r of detalle.values()) cerrar(r)
  return { total, porVendedor: detalle }
}

/** Actividad reciente: últimas ventas y movimientos de inventario, mezclados por fecha. */
export async function getActividadReciente({ vendedorId, limite = 8 } = {}) {
  const [ventas, movimientos] = await Promise.all([
    porVendedor(
      db()
        .from('sales')
        .select('id, sale_number, sale_date, total, sale_status, seller_id, vendedor:profiles!sales_seller_id_fkey(full_name)')
        .order('sale_date', { ascending: false })
        .limit(limite),
      vendedorId,
    ),
    porVendedor(
      db()
        .from('inventory_movements')
        .select('id, movement_type, quantity, created_at, seller_id, producto:products(name), vendedor:profiles!inventory_movements_seller_id_fkey(full_name)')
        .neq('movement_type', 'sale') // las ventas ya aparecen como venta
        .order('created_at', { ascending: false })
        .limit(limite),
      vendedorId,
    ),
  ])
  const error = ventas.error || movimientos.error
  if (error) throw error

  const eventos = [
    ...ventas.data.map((v) => ({
      id: `v-${v.id}`,
      ventaId: v.id,
      tipo: 'venta',
      fecha: v.sale_date,
      vendedor: v.vendedor?.full_name,
      texto: `Venta ${v.sale_number ?? ''}`.trim(),
      monto: num(v.total),
      estado: v.sale_status,
    })),
    ...movimientos.data.map((m) => ({
      id: `m-${m.id}`,
      tipo: 'inventario',
      fecha: m.created_at,
      vendedor: m.vendedor?.full_name,
      texto: `${TIPOS_MOVIMIENTO[m.movement_type]?.texto ?? m.movement_type}: ${m.producto?.name ?? 'producto'}`,
      cantidad: m.quantity,
      movimiento: m.movement_type,
    })),
  ]
  return eventos.sort((a, b) => new Date(b.fecha) - new Date(a.fecha)).slice(0, limite)
}
