import { MessageCircle } from 'lucide-react'
import Button from '@/components/ui/Button.jsx'
import { crearEnlaceWhatsApp } from '@/utils/whatsapp.js'
import { mensajeProducto } from './whatsappMensaje.js'

/**
 * Botón de WhatsApp hacia el vendedor DUEÑO del producto (número de su perfil público).
 * Abrir el chat es una consulta, NO una venta: no se registra nada en la base.
 * Si el vendedor no tiene un número válido, lo dice en lugar de abrir un enlace roto.
 */
export default function WhatsAppButton({ producto, tamano = 'md', bloque = false, texto }) {
  const agotado = producto.disponible === false
  const etiqueta = texto ?? (agotado ? 'Preguntar por disponibilidad' : 'Consultar por WhatsApp')
  const enlace = crearEnlaceWhatsApp(producto.whatsapp, mensajeProducto(producto))

  if (!enlace) {
    return (
      <p className="texto-tenue whatsapp-no-disponible" role="note">
        Este vendedor aún no tiene WhatsApp registrado.
      </p>
    )
  }

  return (
    <Button
      variante={agotado ? 'contorno' : 'whatsapp'}
      icono={MessageCircle}
      href={enlace}
      tamano={tamano}
      bloque={bloque}
      aria-label={`${etiqueta}: ${producto.nombre} (se abre WhatsApp)`}
    >
      {etiqueta}
    </Button>
  )
}
