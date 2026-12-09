import { useId } from 'react'
import { ChevronLeft, ChevronRight } from 'lucide-react'
import { aTextoMes, deTextoMes, formatearMes, mesActual, mesAnterior } from '@/utils/fechas.js'
import './PanelFiltros.css'

const mesSiguiente = ({ anio, mes }) => (mes === 12 ? { anio: anio + 1, mes: 1 } : { anio, mes: mes + 1 })

/** Selector de mes con botones anterior/siguiente. No permite meses futuros. */
export default function MonthPicker({ periodo, onCambiar }) {
  const id = useId()
  const hoy = mesActual()
  const esActual = aTextoMes(periodo) >= aTextoMes(hoy)

  return (
    <div className="filtro filtro--mes">
      <label htmlFor={id} className="filtro__etiqueta">
        Mes
      </label>
      <div className="filtro__mes">
        <button type="button" className="filtro__flecha" onClick={() => onCambiar(mesAnterior(periodo))} aria-label="Mes anterior">
          <ChevronLeft size={18} aria-hidden="true" />
        </button>
        <input
          id={id}
          type="month"
          className="filtro__control"
          value={aTextoMes(periodo)}
          max={aTextoMes(hoy)}
          onChange={(e) => {
            const p = deTextoMes(e.target.value)
            if (p) onCambiar(p)
          }}
          aria-describedby={`${id}-texto`}
        />
        <button
          type="button"
          className="filtro__flecha"
          onClick={() => onCambiar(mesSiguiente(periodo))}
          disabled={esActual}
          aria-label="Mes siguiente"
        >
          <ChevronRight size={18} aria-hidden="true" />
        </button>
      </div>
      <span id={`${id}-texto`} className="solo-lectores">
        {formatearMes(periodo)}
      </span>
    </div>
  )
}
