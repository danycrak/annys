import { Loader2 } from 'lucide-react'
import './LoadingScreen.css'

export default function LoadingScreen({ texto = 'Cargando…' }) {
  return (
    <div className="pantalla-carga" role="status" aria-live="polite">
      <Loader2 className="pantalla-carga__icono" size={32} aria-hidden="true" />
      <span>{texto}</span>
    </div>
  )
}
