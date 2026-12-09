import { requireSupabase } from '@/lib/supabase.js'

/**
 * Inventario (Fase 6). El stock SOLO cambia con la función de la base adjust_inventory:
 * bloquea la fila del producto (operaciones simultáneas no se pisan), nunca deja stock
 * negativo, comprueba que el producto sea tuyo (o que seas admin) y registra el movimiento
 * con responsable. Los movimientos no se editan ni se borran: se corrigen con otro movimiento.
 */

const db = () => requireSupabase()

/** Operaciones que ofrece la interfaz → tipo real de la base. */
export const OPERACIONES = {
  entrada: {
    tipo: 'entry',
    texto: 'Entrada de mercancía',
    ayuda: 'Suma unidades (compra, reposición). Motivo opcional.',
    etiquetaCantidad: 'Unidades que entran',
    motivoObligatorio: false,
  },
  salida: {
    tipo: 'exit',
    texto: 'Salida (ajuste negativo)',
    ayuda: 'Resta unidades por daño, pérdida, muestra o uso. Motivo obligatorio.',
    etiquetaCantidad: 'Unidades que salen',
    motivoObligatorio: true,
  },
  correccion: {
    tipo: 'adjustment',
    texto: 'Corrección por conteo',
    ayuda: 'Escribe cuántas unidades contaste: se ajusta hacia arriba o hacia abajo. Motivo obligatorio.',
    etiquetaCantidad: 'Unidades contadas',
    motivoObligatorio: true,
  },
}

/** Cómo se muestra cada tipo real en el historial (incluye los de ventas). */
export const TIPOS_MOVIMIENTO = {
  entry: { texto: 'Entrada', tono: 'exito' },
  exit: { texto: 'Salida', tono: 'aviso' },
  adjustment: { texto: 'Corrección', tono: 'info' },
  sale: { texto: 'Venta', tono: 'marca' },
  return: { texto: 'Devolución', tono: 'neutro' },
}

/** Resultado esperado (solo para la vista previa; la base hace el cálculo real). */
export function stockResultante(operacion, stockActual, cantidad) {
  const n = Number(cantidad)
  if (!Number.isInteger(n) || n < 0) return null
  if (operacion === 'entrada') return stockActual + n
  if (operacion === 'salida') return stockActual - n
  return n
}

/** Registra un movimiento. Devuelve el movimiento creado. */
export async function moverInventario({ productId, operacion, cantidad, motivo }) {
  const op = OPERACIONES[operacion]
  const { data, error } = await db().rpc('adjust_inventory', {
    p_product_id: productId,
    p_movement_type: op.tipo,
    p_quantity: Number(cantidad),
    p_description: motivo?.trim() || null,
  })
  if (error) throw error
  return data
}

/**
 * Historial. Sin filtros: el de todo lo que el usuario puede ver (RLS: el admin todo,
 * cada vendedora lo suyo). productoId: solo ese producto.
 */
export async function listMovimientos({ productoId, vendedorId, tipo, limite = 100 } = {}) {
  let q = db()
    .from('inventory_movements')
    .select(
      'id, product_id, movement_type, quantity, previous_stock, new_stock, description, created_at, seller_id, producto:products(name), vendedor:profiles!inventory_movements_seller_id_fkey(full_name), responsable:profiles!inventory_movements_created_by_fkey(full_name)',
    )
    .order('created_at', { ascending: false })
    .limit(limite)
  if (productoId) q = q.eq('product_id', productoId)
  if (vendedorId) q = q.eq('seller_id', vendedorId)
  if (tipo) q = q.eq('movement_type', tipo)
  const { data, error } = await q
  if (error) throw error
  return data.map((m) => ({
    id: m.id,
    productoId: m.product_id,
    producto: m.producto?.name ?? '—',
    vendedor: m.vendedor?.full_name ?? '—',
    tipo: m.movement_type,
    // Con signo: + sube el stock, − lo baja.
    cambio: m.new_stock - m.previous_stock,
    cantidad: m.quantity,
    anterior: m.previous_stock,
    resultante: m.new_stock,
    responsable: m.responsable?.full_name ?? 'No registrado',
    motivo: m.description ?? '',
    fecha: m.created_at,
  }))
}

/** Estado del stock frente al mínimo configurado. */
export function estadoStock(stock, minimo) {
  if (stock <= 0) return 'agotado'
  if (stock <= minimo) return 'bajo'
  return 'normal'
}

export function mensajeErrorInventario(error) {
  const texto = error?.message ?? ''
  if (/Stock insuficiente/i.test(texto)) return texto.replace('Stock insuficiente: hay', 'No hay suficiente stock: hay')
  if (/motivo/i.test(texto)) return 'Indica el motivo (al menos 3 caracteres).'
  if (/coincide/i.test(texto)) return 'El conteo es igual al stock actual: no hay nada que corregir.'
  if (/mayor que cero/i.test(texto)) return 'La cantidad debe ser un número entero mayor que cero.'
  if (error?.code === '42501') return 'No puedes mover el inventario de este producto.'
  return 'No se pudo registrar el movimiento. Revisa tu conexión e inténtalo de nuevo.'
}
