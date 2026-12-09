import Badge from '@/components/ui/Badge.jsx'
import { estadoStock } from '@/services/inventoryService.js'

const ESTADOS = {
  agotado: { tono: 'error', texto: 'Agotado' },
  bajo: { tono: 'aviso', texto: 'Stock bajo' },
  normal: { tono: 'exito', texto: 'Stock normal' },
}

/** Indicador de stock: normal, bajo (≤ mínimo) o agotado (0). conCantidad muestra las unidades. */
export default function InventoryBadge({ stock, minimo, conCantidad = false }) {
  const e = ESTADOS[estadoStock(stock, minimo)]
  return (
    <Badge tono={e.tono}>
      {conCantidad ? `${stock} ${stock === 1 ? 'unidad' : 'unidades'} · ${e.texto}` : e.texto}
    </Badge>
  )
}
