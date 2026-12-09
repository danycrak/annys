import { useCallback, useMemo, useRef, useState } from 'react'
import { CircleAlert, CircleCheck, Info, X } from 'lucide-react'
import { ToastContext } from './toastContextInstance.js'
import '@/components/ui/Toast.css'

const ICONOS = { exito: CircleCheck, error: CircleAlert, info: Info }
const DURACION_MS = 4500

/**
 * Avisos breves (toasts). Uso: const { avisar } = useToast(); avisar('Guardado', 'exito')
 * Se anuncian a lectores de pantalla con aria-live.
 */
export function ToastProvider({ children }) {
  const [avisos, setAvisos] = useState([])
  const siguienteId = useRef(1)

  const cerrar = useCallback((id) => setAvisos((lista) => lista.filter((a) => a.id !== id)), [])

  const avisar = useCallback(
    (texto, tono = 'info') => {
      const id = siguienteId.current++
      setAvisos((lista) => [...lista.slice(-2), { id, texto, tono }])
      setTimeout(() => cerrar(id), DURACION_MS)
    },
    [cerrar],
  )

  const valor = useMemo(() => ({ avisar }), [avisar])

  return (
    <ToastContext.Provider value={valor}>
      {children}
      <div className="toasts" aria-live="polite" aria-atomic="false">
        {avisos.map(({ id, texto, tono }) => {
          const Icono = ICONOS[tono] ?? Info
          return (
            <div key={id} className={`toast toast--${tono}`} role={tono === 'error' ? 'alert' : 'status'}>
              <Icono size={20} aria-hidden="true" className="toast__icono" />
              <span className="toast__texto">{texto}</span>
              <button type="button" className="toast__cerrar" onClick={() => cerrar(id)} aria-label="Cerrar aviso">
                <X size={16} aria-hidden="true" />
              </button>
            </div>
          )
        })}
      </div>
    </ToastContext.Provider>
  )
}
