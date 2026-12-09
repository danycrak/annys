import Alert from '@/components/ui/Alert.jsx'
import Button from '@/components/ui/Button.jsx'
import { estadoStock } from '@/services/inventoryService.js'
import './ProductList.css'

/**
 * Aviso de inventario para una lista de productos ACTIVOS: cuántos están agotados o bajo mínimo.
 * onVer(estado) aplica el filtro correspondiente. No muestra nada si todo está bien.
 */
export default function StockAlert({ productos, onVer }) {
  const activos = (productos ?? []).filter((p) => p.activo)
  const agotados = activos.filter((p) => estadoStock(p.stock, p.minimo) === 'agotado').length
  const bajos = activos.filter((p) => estadoStock(p.stock, p.minimo) === 'bajo').length
  if (!agotados && !bajos) return null
  const partes = [
    agotados && `${agotados} ${agotados === 1 ? 'producto agotado' : 'productos agotados'} (no se muestran en la tienda)`,
    bajos && `${bajos} con stock bajo`,
  ].filter(Boolean)
  return (
    <div className="alerta-stock">
      <Alert
        tipo={agotados ? 'error' : 'aviso'}
        accion={
          onVer && (
            <span className="alerta-stock__acciones">
              {agotados > 0 && (
                <Button variante="fantasma" tamano="sm" onClick={() => onVer('agotados')}>
                  Ver agotados
                </Button>
              )}
              {bajos > 0 && (
                <Button variante="fantasma" tamano="sm" onClick={() => onVer('stock-bajo')}>
                  Ver stock bajo
                </Button>
              )}
            </span>
          )
        }
      >
        {partes.join(' y ')}.
      </Alert>
    </div>
  )
}
