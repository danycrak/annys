import { requireSupabase } from '@/lib/supabase.js'

/**
 * ANNYS AI (Fase 10). El navegador NUNCA habla con el proveedor de IA ni conoce su clave:
 * llama a la Edge Function "annys-ai" con la sesión del usuario. La función decide el alcance
 * (un vendedor siempre se analiza a sí mismo), lee las cifras de SQL y aplica los límites.
 */
const FUNCION = 'annys-ai'
const db = () => requireSupabase()

const MENSAJES = {
  sin_sesion: 'Tu sesión expiró. Vuelve a iniciar sesión.',
  cuenta_inactiva: 'Tu cuenta está inactiva.',
  sin_permiso: 'No tienes permiso para ver esos datos.',
  limite_diario: 'Llegaste al límite diario de ANNYS AI. Vuelve mañana.',
  pedido_en_curso: 'Ya hay un pedido en curso. Espera a que termine.',
  tope_mensual: 'ANNYS AI alcanzó el tope de gasto de este mes. Avisa al administrador.',
  ia_desactivada: 'ANNYS AI está desactivado por el administrador.',
  ia_no_configurada: 'ANNYS AI todavía no está configurado (falta la clave del proveedor).',
  proveedor_ocupado: 'El servicio de IA está saturado. Intenta en unos minutos.',
  proveedor_clave: 'La clave del proveedor de IA no es válida. Avisa al administrador.',
  proveedor_caido: 'El servicio de IA no respondió. Intenta de nuevo.',
  respuesta_vacia: 'La IA no devolvió una respuesta completa. Intenta de nuevo.',
  respuesta_invalida: 'La IA devolvió un formato inesperado. Intenta de nuevo.',
}

/** Error con código legible para la interfaz. */
export class ErrorAnnysAI extends Error {
  constructor(codigo, mensaje) {
    super(mensaje)
    this.codigo = codigo
  }
}

async function invocar(cuerpo) {
  const { data, error } = await db().functions.invoke(FUNCION, { body: cuerpo })
  if (!error) return data
  let detalle = null
  try {
    detalle = await error.context?.json?.()
  } catch {
    /* sin cuerpo JSON */
  }
  const codigo = detalle?.error?.codigo ?? (error.name === 'FunctionsFetchError' ? 'sin_conexion' : 'error')
  const mensaje =
    MENSAJES[codigo] ??
    detalle?.error?.mensaje ??
    (codigo === 'sin_conexion'
      ? 'No se pudo contactar con ANNYS AI. Revisa tu conexión o que la función esté desplegada.'
      : 'ANNYS AI no pudo completar el pedido. Intenta de nuevo.')
  throw new ErrorAnnysAI(codigo, mensaje)
}

/** Análisis del periodo. vendedorId solo lo tiene en cuenta el servidor si eres administrador. */
export function generarAnalisis({ desde, hasta, vendedorId }) {
  return invocar({ accion: 'analizar', desde, hasta, vendedor: vendedorId || null })
}

/** Pregunta al asistente. historial: [{ rol: 'usuario'|'asistente', texto }] (se envían los 6 últimos). */
export function preguntar({ desde, hasta, vendedorId, mensaje, historial = [] }) {
  return invocar({ accion: 'preguntar', desde, hasta, vendedor: vendedorId || null, mensaje, historial: historial.slice(-6) })
}

/** Uso de hoy y límites del usuario actual. */
export async function getUsoHoy() {
  const { data, error } = await db().rpc('ai_usage_today')
  if (error) throw error
  return data
}

export const TIPOS_INSIGHT = {
  summary: 'Resumen',
  recommendation: 'Recomendación',
  profitability: 'Rentabilidad',
  expense: 'Gastos',
  inventory_alert: 'Inventario',
  featured_product: 'Producto destacado',
}

/** Historial de análisis guardados (RLS: los propios; el admin ve todos). Oculta los vencidos. */
export async function listHistorial({ tipo = '', verDescartados = false, limite = 60 } = {}) {
  let q = db()
    .from('ai_insights')
    .select('id, seller_id, insight_type, title, description, priority, data_reference, generated_at, expires_at, is_read, is_dismissed, scope, period_from, period_to, model, request_id, seller:profiles!ai_insights_seller_id_fkey(full_name)')
    .or(`expires_at.is.null,expires_at.gt."${new Date().toISOString()}"`)
    .order('generated_at', { ascending: false })
    .limit(limite)
  if (tipo) q = q.eq('insight_type', tipo)
  if (!verDescartados) q = q.eq('is_dismissed', false)
  const { data, error } = await q
  if (error) throw error
  return data
}

export async function marcarLeido(id, leido = true) {
  const { error } = await db().from('ai_insights').update({ is_read: leido }).eq('id', id)
  if (error) throw error
}

export async function descartar(id, descartado = true) {
  const { error } = await db().from('ai_insights').update({ is_dismissed: descartado }).eq('id', id)
  if (error) throw error
}

/**
 * Alertas de inventario calculadas por SQL (report_products), no por la IA:
 * se muestran aunque la IA falle o no haya cuota.
 */
export function alertasInventario(productos = []) {
  const activos = productos.filter((p) => p.active)
  return {
    bajoMinimo: activos.filter((p) => p.stock <= p.minimum_stock).sort((a, b) => a.stock - b.stock),
    sinVenta: activos
      .filter((p) => p.stock > 0 && (p.days_without_sale ?? 0) >= 60)
      .sort((a, b) => (b.days_without_sale ?? 0) - (a.days_without_sale ?? 0)),
  }
}
