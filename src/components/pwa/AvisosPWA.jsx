import { RefreshCw, WifiOff } from 'lucide-react'
import { actualizar } from '@/pwa/pwa.js'
import { usePWA } from '@/pwa/usePWA.js'
import './PWA.css'

/** Avisos globales de la PWA: sin conexión y versión nueva disponible. */
export default function AvisosPWA() {
  const { enLinea, hayVersionNueva } = usePWA()
  return (
    <>
      {!enLinea && (
        <div className="pwa-aviso pwa-aviso--sin-red" role="status">
          <WifiOff size={18} aria-hidden="true" />
          <span>Sin conexión. Lo que ves puede no estar actualizado y no se puede guardar nada hasta que vuelva internet.</span>
        </div>
      )}
      {hayVersionNueva && enLinea && (
        <div className="pwa-aviso pwa-aviso--version" role="status">
          <RefreshCw size={18} aria-hidden="true" />
          <span>Hay una versión nueva de ANNYS.</span>
          <button type="button" className="pwa-aviso__boton" onClick={actualizar}>
            Actualizar
          </button>
        </div>
      )}
    </>
  )
}
