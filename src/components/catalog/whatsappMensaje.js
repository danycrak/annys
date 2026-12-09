import { formatearPrecio } from '@/utils/format.js'
import { rutaProducto } from '@/routes/paths.js'

/** Enlace público y compartible de un producto. */
export function enlaceProducto(id) {
  return typeof window !== 'undefined' ? `${window.location.origin}${rutaProducto(id)}` : rutaProducto(id)
}

/**
 * Mensaje prellenado para consultar un producto por WhatsApp, con datos reales.
 * agotado: pregunta por disponibilidad en lugar de presentarlo como disponible.
 */
export function mensajeProducto(producto) {
  const agotado = producto.disponible === false
  return [
    agotado
      ? 'Hola, vi este producto en ANNYS y aparece agotado. ¿Volverá a estar disponible?'
      : 'Hola, vi este producto en ANNYS y quisiera más información:',
    `Producto: ${producto.nombre}`,
    `Precio: ${formatearPrecio(producto.precio)}`,
    `Enlace: ${enlaceProducto(producto.id)}`,
    agotado ? '¡Gracias!' : '¿Me puedes ayudar con más información?',
  ].join('\n')
}
