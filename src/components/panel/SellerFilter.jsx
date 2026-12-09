import { useId } from 'react'
import { useDatos } from '@/hooks/useDatos.js'
import { listSellers } from '@/services/panelService.js'
import './PanelFiltros.css'

/** Filtro por vendedor (solo se muestra al admin). */
export default function SellerFilter({ valor, onCambiar }) {
  const id = useId()
  const { datos } = useDatos(listSellers, [])
  return (
    <div className="filtro">
      <label htmlFor={id} className="filtro__etiqueta">
        Vendedor
      </label>
      <select id={id} className="filtro__control" value={valor} onChange={(e) => onCambiar(e.target.value)}>
        <option value="">Todos los vendedores</option>
        {(datos ?? []).map((v) => (
          <option key={v.id} value={v.id}>
            {v.full_name}
            {v.active ? '' : ' (inactivo)'}
          </option>
        ))}
      </select>
    </div>
  )
}
