import { useId } from 'react'
import './PanelFiltros.css'

/** Filtro de lista desplegable genérico. opciones: [{ valor, texto }] */
export default function SelectFilter({ etiqueta, valor, opciones, onCambiar }) {
  const id = useId()
  return (
    <div className="filtro">
      <label htmlFor={id} className="filtro__etiqueta">
        {etiqueta}
      </label>
      <select id={id} className="filtro__control" value={valor} onChange={(e) => onCambiar(e.target.value)}>
        {opciones.map((o) => (
          <option key={o.valor} value={o.valor}>
            {o.texto}
          </option>
        ))}
      </select>
    </div>
  )
}
