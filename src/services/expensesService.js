import { requireSupabase } from '@/lib/supabase.js'

/**
 * Registro de gastos (Fase 9). RLS: cada vendedor gestiona solo sus gastos; el admin, todos.
 * La base impide crear, editar o borrar gastos de meses cerrados.
 * Comprar mercadería para vender NO es un gasto: su costo entra al vender (costo de ventas).
 */
const db = () => requireSupabase()

export const CATEGORIAS_GASTO = [
  'Transporte',
  'Marketing',
  'Empaque e insumos',
  'Servicios',
  'Comisiones y tarifas',
  'Otros',
]

export const METODOS_GASTO = { efectivo: 'Efectivo', transferencia: 'Transferencia', tarjeta: 'Tarjeta', otro: 'Otro' }

/** Valida el formulario. Devuelve { campo: mensaje }. */
export function validarGasto(g, hoy) {
  const e = {}
  const desc = (g.descripcion ?? '').trim()
  if (desc.length < 3) e.descripcion = 'Escribe una descripción (al menos 3 caracteres).'
  else if (desc.length > 200) e.descripcion = 'Máximo 200 caracteres.'
  if (!CATEGORIAS_GASTO.includes(g.categoria)) e.categoria = 'Elige una categoría.'
  const monto = Number(g.monto)
  if (!g.monto || !Number.isFinite(monto) || monto <= 0) e.monto = 'El monto debe ser mayor que cero.'
  else if (!/^\d+([.,]\d{1,2})?$/.test(String(g.monto).trim())) e.monto = 'Usa como máximo 2 decimales.'
  else if (monto > 100000) e.monto = 'El monto parece demasiado alto.'
  if (!/^\d{4}-\d{2}-\d{2}$/.test(g.fecha ?? '')) e.fecha = 'Indica la fecha del gasto.'
  else if (g.fecha > hoy) e.fecha = 'La fecha no puede ser futura.'
  if ((g.notas ?? '').length > 500) e.notas = 'Máximo 500 caracteres.'
  return e
}

const fila = (g) => ({
  description: g.descripcion.trim(),
  expense_category: g.categoria,
  amount: Number(String(g.monto).replace(',', '.')),
  expense_date: g.fecha,
  payment_method: g.metodo || null,
  notes: g.notas?.trim() || null,
})

export async function crearGasto(g, sellerId) {
  const { data, error } = await db()
    .from('expenses')
    .insert({ ...fila(g), seller_id: sellerId })
    .select('id')
    .single()
  if (error) throw error
  return data
}

export async function actualizarGasto(id, g) {
  const { error } = await db().from('expenses').update(fila(g)).eq('id', id)
  if (error) throw error
}

export async function eliminarGasto(id) {
  const { error, count } = await db().from('expenses').delete({ count: 'exact' }).eq('id', id)
  if (error) throw error
  if (count === 0) throw new Error('No se encontró el gasto o no tienes permiso.')
}

export function mensajeErrorGasto(error) {
  const t = error?.message ?? ''
  if (/cerrad/i.test(t)) return 'Ese mes ya está cerrado: sus gastos no se pueden crear, cambiar ni borrar.'
  if (/expenses_category_check/.test(t)) return 'Elige una categoría de la lista.'
  if (/expenses_description_check/.test(t)) return 'La descripción debe tener entre 3 y 200 caracteres.'
  if (/amount/.test(t)) return 'Revisa el monto.'
  if (error?.code === '42501') return 'No tienes permiso para esta operación.'
  return t.startsWith('No se encontró') ? t : 'No se pudo guardar el gasto. Revisa tu conexión e inténtalo de nuevo.'
}
