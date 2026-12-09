import { useState } from 'react'
import { Download, Share, SquarePlus } from 'lucide-react'
import Modal from '@/components/ui/Modal.jsx'
import { esIOS, instalar } from '@/pwa/pwa.js'
import { usePWA } from '@/pwa/usePWA.js'
import './PWA.css'

/**
 * Botón "Instalar app". Android/computadora: abre el aviso del navegador.
 * iPhone/iPad: explica cómo agregarla a la pantalla de inicio. Se oculta si ya está instalada.
 */
export default function BotonInstalar({ className = '' }) {
  const { puedeInstalar, instalada } = usePWA()
  const [ayudaIOS, setAyudaIOS] = useState(false)
  const ios = esIOS()

  if (instalada || (!puedeInstalar && !ios)) return null

  return (
    <>
      <button
        type="button"
        className={`pwa-instalar ${className}`}
        onClick={() => (puedeInstalar ? instalar() : setAyudaIOS(true))}
      >
        <Download size={18} aria-hidden="true" />
        <span>Instalar app</span>
      </button>
      {ios && (
        <Modal abierto={ayudaIOS} onCerrar={() => setAyudaIOS(false)} titulo="Instalar ANNYS en tu iPhone" ancho="sm">
          <ol className="pwa-pasos">
            <li>
              Abre esta página en <strong>Safari</strong>.
            </li>
            <li>
              Toca <Share size={16} aria-label="Compartir" /> <strong>Compartir</strong>.
            </li>
            <li>
              Elige <SquarePlus size={16} aria-hidden="true" /> <strong>Agregar a inicio</strong> y luego{' '}
              <strong>Agregar</strong>.
            </li>
          </ol>
        </Modal>
      )}
    </>
  )
}
