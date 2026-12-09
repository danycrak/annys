/**
 * WhatsApp (Fase 7). Los números salen SIEMPRE del perfil del vendedor dueño del producto
 * (vista catalog_products); nunca se escriben en el código.
 * Importante: abrir WhatsApp NO registra una venta. Las ventas se registran a mano desde el panel.
 */

/**
 * Devuelve el número en formato internacional para wa.me (solo dígitos) o null si no es válido.
 * Ecuador: 0991234567 → 593991234567, 991234567 → 593991234567, 593991234567 se mantiene.
 * Otros países: se aceptan de 11 a 15 dígitos que no empiecen con 0 (ya incluyen su código).
 */
export function normalizarWhatsApp(numero) {
  const d = String(numero ?? '').replace(/\D/g, '')
  if (!d) return null
  if (/^09\d{8}$/.test(d)) return `593${d.slice(1)}`
  if (/^9\d{8}$/.test(d)) return `593${d}`
  if (d.startsWith('593')) return /^5939\d{8}$/.test(d) ? d : null
  if (/^[1-9]\d{10,14}$/.test(d)) return d
  return null
}

/** Para mostrar: +593 99 123 4567 */
export function formatearWhatsApp(numero) {
  const n = normalizarWhatsApp(numero)
  if (!n) return ''
  if (n.startsWith('593')) return `+593 ${n.slice(3, 5)} ${n.slice(5, 8)} ${n.slice(8)}`
  return `+${n}`
}

/**
 * Enlace wa.me hacia el número dado, o undefined si el número no es válido
 * (así nunca se abre un enlace roto).
 */
export function crearEnlaceWhatsApp(numero, mensaje = '') {
  const n = normalizarWhatsApp(numero)
  if (!n) return undefined
  const texto = mensaje ? `?text=${encodeURIComponent(mensaje)}` : ''
  return `https://wa.me/${n}${texto}`
}
