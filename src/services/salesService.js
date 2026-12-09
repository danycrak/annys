import { requireSupabase } from '@/lib/supabase.js'

/**
 * Ventas, pagos y devoluciones (Fase 8).
 *
 * Todo lo que cambia dinero o stock pasa por funciones de la base, que trabajan en UNA transacción:
 * - create_sale: valida dueño, producto activo y stock; calcula totales; congela precio y costo;
 *   descuenta stock y registra movimientos. Si algo falla, no queda nada a medias.
 * - register_payment / void_payment: historial de abonos; nunca se cobra más que el saldo.
 * - return_sale_items / cancel_sale: devolución parcial o anulación con movimientos compensatorios
 *   y reembolso de lo cobrado de más. No se puede devolver dos veces la misma unidad.
 * Los importes que ve la pantalla antes de guardar son solo una vista previa: manda el servidor.
 * RLS: cada vendedor ve solo lo suyo; el admin, todo.
 */

const db = () => requireSupabase()
const num = (v) => Number(v ?? 0)

export const ESTADOS_PAGO = {
  paid: { texto: 'Pagada', tono: 'exito' },
  partial: { texto: 'Pago parcial', tono: 'aviso' },
  pending: { texto: 'Por cobrar', tono: 'error' },
}

export const ESTADOS_VENTA = {
  completed: { texto: 'Vigente', tono: 'exito' },
  returned: { texto: 'Devuelta', tono: 'neutro' },
  cancelled: { texto: 'Anulada', tono: 'neutro' },
}

/** Estados que se pueden filtrar en el historial (pago de ventas vigentes, o estado de la venta). */
export const FILTRO_ESTADO = {
  saldo: 'Con saldo pendiente',
  pending: 'Por cobrar (sin pagos)',
  partial: 'Pago parcial',
  paid: 'Pagadas',
  returned: 'Devueltas',
  cancelled: 'Anuladas',
}

export const METODOS_PAGO = {
  cash: 'Efectivo',
  transfer: 'Transferencia',
  card: 'Tarjeta',
  other: 'Otro',
}

/** Identificador único por intento: si se envía dos veces, la base no duplica. */
export const nuevoIdPeticion = () => crypto.randomUUID()

/** Redondeo a centavos para la vista previa. */
export const centavos = (n) => Math.round((Number(n) + Number.EPSILON) * 100) / 100

/** 'AAAA-MM-DD' (fecha de Ecuador) → instante de inicio de ese día. */
const inicioDia = (fecha) => `${fecha}T00:00:00-05:00`
/** Día siguiente a 'AAAA-MM-DD' (para filtros con límite excluido). */
function diaSiguiente(fecha) {
  const [a, m, d] = fecha.split('-').map(Number)
  const f = new Date(Date.UTC(a, m - 1, d + 1))
  return f.toISOString().slice(0, 10)
}

/** Hoy en Ecuador como 'AAAA-MM-DD'. */
export function hoyEcuador() {
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Guayaquil' }).format(new Date())
}

/** Texto de búsqueda seguro para un filtro .or() de PostgREST. */
function limpiarBusqueda(texto) {
  return (texto ?? '')
    .replace(/[*,()"\\]/g, ' ')
    .replace(/[%_]/g, (c) => `\\${c}`)
    .trim()
    .slice(0, 60)
}

function venta(v) {
  return {
    ...v,
    subtotal: num(v.subtotal),
    discount: num(v.discount),
    total: num(v.total),
    amount_paid: num(v.amount_paid),
    returned_amount: num(v.returned_amount),
    net_total: num(v.net_total),
    balance: num(v.balance),
  }
}

/**
 * Historial de ventas (vista sales_overview: total neto, saldo, unidades).
 * desde / hasta: 'AAAA-MM-DD' (ambos incluidos). estadoPago / estadoVenta: claves de arriba.
 */
export async function listSales({ desde, hasta, vendedorId, estadoPago, estadoVenta, busqueda } = {}) {
  let q = db()
    .from('sales_overview')
    .select(
      'id, sale_number, sale_date, seller_id, seller_name, customer_name, subtotal, discount, total, amount_paid, payment_status, sale_status, units, returned_units, returned_amount, net_total, balance, has_partial_return',
    )
    .order('sale_date', { ascending: false })
    .limit(500)
  if (desde) q = q.gte('sale_date', inicioDia(desde))
  if (hasta) q = q.lt('sale_date', inicioDia(diaSiguiente(hasta)))
  if (vendedorId) q = q.eq('seller_id', vendedorId)
  if (estadoPago === 'saldo') q = q.in('payment_status', ['pending', 'partial']).eq('sale_status', 'completed')
  else if (estadoPago) q = q.eq('payment_status', estadoPago).eq('sale_status', 'completed')
  if (estadoVenta) q = q.eq('sale_status', estadoVenta)
  const texto = limpiarBusqueda(busqueda)
  if (texto) q = q.or(`sale_number.ilike.*${texto}*,customer_name.ilike.*${texto}*`)
  const { data, error } = await q
  if (error) throw error
  return data.map(venta)
}

/** Una venta con su detalle, abonos y devoluciones. Devuelve null si no existe o no es tuya. */
export async function getSale(id) {
  const [cabecera, items, pagos, devoluciones] = await Promise.all([
    db().from('sales_overview').select('*').eq('id', id).maybeSingle(),
    db()
      .from('sale_items')
      .select('id, product_id, product_name, quantity, unit_price, unit_cost, line_total, devueltos:sale_return_items(quantity)')
      .eq('sale_id', id)
      .order('product_name'),
    db()
      .from('sale_payments')
      .select(
        'id, kind, amount, paid_at, method, reference, notes, created_at, voided_at, void_reason, registro:profiles!sale_payments_created_by_fkey(full_name), anulo:profiles!sale_payments_voided_by_fkey(full_name)',
      )
      .eq('sale_id', id)
      .order('paid_at')
      .order('created_at'),
    db()
      .from('sale_returns')
      .select(
        'id, kind, reason, returned_amount, refund_amount, created_at, responsable:profiles!sale_returns_created_by_fkey(full_name), items:sale_return_items(quantity, unit_price, line_total, sale_item_id)',
      )
      .eq('sale_id', id)
      .order('created_at'),
  ])
  const error = cabecera.error || items.error || pagos.error || devoluciones.error
  if (error) throw error
  if (!cabecera.data) return null
  return {
    ...venta(cabecera.data),
    items: items.data.map((i) => {
      const devuelto = (i.devueltos ?? []).reduce((t, d) => t + d.quantity, 0)
      return {
        ...i,
        unit_price: num(i.unit_price),
        unit_cost: num(i.unit_cost),
        line_total: num(i.line_total),
        devuelto,
        pendiente: i.quantity - devuelto,
      }
    }),
    pagos: pagos.data.map((p) => ({ ...p, amount: num(p.amount) })),
    devoluciones: devoluciones.data.map((d) => ({
      ...d,
      returned_amount: num(d.returned_amount),
      refund_amount: num(d.refund_amount),
    })),
  }
}

/** Productos propios que se pueden vender ahora (activos y con stock). */
export async function listProductosVendibles(sellerId) {
  const { data, error } = await db()
    .from('products')
    .select('id, name, sale_price, stock, categoria:categories(name)')
    .eq('seller_id', sellerId)
    .eq('active', true)
    .gt('stock', 0)
    .order('name')
  if (error) throw error
  return data.map((p) => ({
    id: p.id,
    nombre: p.name,
    precio: num(p.sale_price),
    stock: p.stock,
    categoria: p.categoria?.name ?? null,
  }))
}

/**
 * Registra una venta. lineas: [{ productId, cantidad }]. fecha: 'AAAA-MM-DD' (hoy = hora actual).
 * La venta siempre queda a nombre de quien inició sesión (no se envía vendedor).
 */
export async function createSale({ idPeticion, lineas, fecha, cliente, telefono, descuento, pagoInicial, metodo, notas }) {
  const esHoy = !fecha || fecha === hoyEcuador()
  const { data, error } = await db().rpc('create_sale', {
    p_client_request_id: idPeticion,
    p_items: lineas.map((l) => ({ product_id: l.productId, quantity: Number(l.cantidad) })),
    p_customer_name: cliente?.trim() || null,
    p_customer_phone: telefono?.trim() || null,
    p_sale_date: esHoy ? new Date().toISOString() : `${fecha}T12:00:00-05:00`,
    p_discount: Number(descuento) || 0,
    p_amount_paid: Number(pagoInicial) || 0,
    p_payment_method: Number(pagoInicial) > 0 ? metodo : null,
    p_notes: notas?.trim() || null,
  })
  if (error) throw error
  return data
}

/** Registra un abono. fecha: 'AAAA-MM-DD' (hoy = hora actual). */
export async function registerPayment({ ventaId, monto, fecha, metodo, referencia, notas, idPeticion }) {
  const esHoy = !fecha || fecha === hoyEcuador()
  const { data, error } = await db().rpc('register_payment', {
    p_sale_id: ventaId,
    p_amount: Number(monto),
    p_paid_at: esHoy ? new Date().toISOString() : `${fecha}T12:00:00-05:00`,
    p_method: metodo,
    p_reference: referencia?.trim() || null,
    p_notes: notas?.trim() || null,
    p_client_request_id: idPeticion,
  })
  if (error) throw error
  return data
}

export async function voidPayment({ pagoId, motivo }) {
  const { data, error } = await db().rpc('void_payment', { p_payment_id: pagoId, p_reason: motivo.trim() })
  if (error) throw error
  return data
}

/** Devolución parcial o total. lineas: [{ saleItemId, cantidad }]. */
export async function returnSaleItems({ ventaId, lineas, motivo, metodoReembolso, idPeticion }) {
  const { data, error } = await db().rpc('return_sale_items', {
    p_sale_id: ventaId,
    p_items: lineas.map((l) => ({ sale_item_id: l.saleItemId, quantity: Number(l.cantidad) })),
    p_reason: motivo.trim(),
    p_refund_method: metodoReembolso,
    p_client_request_id: idPeticion,
  })
  if (error) throw error
  return data
}

/** Anulación completa: devuelve todo el stock pendiente y reembolsa lo cobrado. */
export async function cancelSale({ ventaId, motivo, metodoReembolso, idPeticion }) {
  const { data, error } = await db().rpc('cancel_sale', {
    p_sale_id: ventaId,
    p_reason: motivo.trim(),
    p_refund_method: metodoReembolso,
    p_client_request_id: idPeticion,
  })
  if (error) throw error
  return data
}

/**
 * Vista previa de lo que la base calculará al devolver (descuento proporcional y reembolso).
 * Solo informativa: el servidor hace el cálculo real.
 */
export function previaDevolucion(v, unidades) {
  const bruto = v.items.reduce((t, i) => t + (Number(unidades[i.id]) || 0) * i.unit_price, 0)
  const quedan = v.items.reduce((t, i) => t + i.pendiente - (Number(unidades[i.id]) || 0), 0)
  const yaDevuelto = v.returned_amount
  let devuelto
  if (quedan === 0) devuelto = v.total - yaDevuelto
  else if (v.subtotal > 0) devuelto = Math.min(centavos((bruto * v.total) / v.subtotal), v.total - yaDevuelto)
  else devuelto = 0
  const netoDespues = centavos(v.total - yaDevuelto - devuelto)
  const reembolso = Math.max(centavos(v.amount_paid - netoDespues), 0)
  return { devuelto: centavos(devuelto), netoDespues, reembolso, total: quedan === 0 }
}

/** Mensaje claro a partir del error de la base. */
export function mensajeErrorVenta(error) {
  const texto = error?.message ?? ''
  const reglas = [
    [/Stock insuficiente para "(.+)": hay (\d+) y se piden (\d+)/, (m) => `No hay suficiente stock de «${m[1]}»: quedan ${m[2]} y se piden ${m[3]}.`],
    [/pertenece a otro vendedor/, () => 'Uno de los productos no es tuyo: solo puedes vender tus productos.'],
    [/está inactivo/, () => 'Uno de los productos está inactivo y no se puede vender.'],
    [/supera el saldo pendiente \(([\d.]+)\)/, (m) => `El pago supera el saldo pendiente ($${Number(m[1]).toFixed(2)}).`],
    [/Solo quedan (\d+) unidad\(es\) de "(.+)"/, (m) => `Solo quedan ${m[1]} unidad(es) de «${m[2]}» por devolver.`],
    [/mes .*cerrado/i, () => 'Ese mes ya está cerrado: no se pueden registrar cambios con esa fecha.'],
    [/fecha .*futura/i, () => 'La fecha no puede ser futura.'],
    [/anterior a la venta/, () => 'La fecha del pago no puede ser anterior a la venta.'],
    [/2 decimales/, () => 'Los importes admiten como máximo 2 decimales.'],
    [/descuento/i, () => 'El descuento debe estar entre 0 y el subtotal.'],
    [/monto pagado/i, () => 'El pago inicial debe estar entre 0 y el total.'],
    [/motivo/i, () => 'Indica el motivo (al menos 3 caracteres).'],
    [/ya está anulado/, () => 'Ese pago ya estaba anulado.'],
    [/ya está (devuelta|anulada)/, (m) => `La venta ya está ${m[1]}.`],
    [/No se pueden registrar pagos en una venta (\w+)/, (m) => `No se pueden registrar pagos en una venta ${m[1]}.`],
    [/al menos un producto/i, () => 'Agrega al menos un producto.'],
    [/mayor que cero/, () => 'Las cantidades y montos deben ser mayores que cero.'],
  ]
  for (const [patron, texto2] of reglas) {
    const m = patron.exec(texto)
    if (m) return texto2(m)
  }
  if (error?.code === '42501') return 'No tienes permiso para esta operación.'
  return 'No se pudo completar la operación. Revisa tu conexión e inténtalo de nuevo.'
}
