import { CircleAlert, CircleCheck, Info, TriangleAlert } from 'lucide-react'
import './Alert.css'

const ICONOS = { error: CircleAlert, exito: CircleCheck, info: Info, aviso: TriangleAlert }

/** Mensaje destacado en línea. tipo: 'info' | 'exito' | 'aviso' | 'error' */
export default function Alert({ tipo = 'info', titulo, children, accion }) {
  const Icono = ICONOS[tipo] ?? Info
  return (
    <div className={`alerta alerta--${tipo}`} role={tipo === 'error' ? 'alert' : 'status'}>
      <Icono size={18} aria-hidden="true" className="alerta__icono" />
      <div className="alerta__contenido">
        {titulo && <strong className="alerta__titulo">{titulo}</strong>}
        <span>{children}</span>
      </div>
      {accion && <div className="alerta__accion">{accion}</div>}
    </div>
  )
}
