import { useId } from 'react'
import { RotateCcw } from 'lucide-react'
import SellerFilter from '@/components/panel/SellerFilter.jsx'
import SelectFilter from '@/components/panel/SelectFilter.jsx'
import Button from '@/components/ui/Button.jsx'
import SearchBar from '@/components/ui/SearchBar.jsx'
import { FILTRO_ESTADO } from '@/services/salesService.js'
import '@/components/panel/PanelFiltros.css'

/**
 * Filtros del historial: periodo (desde / hasta), estado, vendedor (solo admin) y búsqueda
 * por número de venta o cliente. Los valores viven en la URL.
 */
export default function SalesFilters({ filtros, esAdmin, hoy, onCambiar, onLimpiar, hayFiltros }) {
  const idDesde = useId()
  const idHasta = useId()
  return (
    <div className="barra-filtros filtros-ventas">
      <SearchBar
        key={filtros.q}
        valorInicial={filtros.q}
        onBuscar={(q) => onCambiar({ q })}
        etiqueta="Buscar ventas"
        placeholder="Nº de venta o cliente"
      />
      <div className="filtro">
        <label htmlFor={idDesde} className="filtro__etiqueta">
          Desde
        </label>
        <input
          id={idDesde}
          type="date"
          className="filtro__control"
          value={filtros.desde}
          max={filtros.hasta || hoy}
          onChange={(e) => e.target.value && onCambiar({ desde: e.target.value })}
        />
      </div>
      <div className="filtro">
        <label htmlFor={idHasta} className="filtro__etiqueta">
          Hasta
        </label>
        <input
          id={idHasta}
          type="date"
          className="filtro__control"
          value={filtros.hasta}
          min={filtros.desde}
          max={hoy}
          onChange={(e) => e.target.value && onCambiar({ hasta: e.target.value })}
        />
      </div>
      <SelectFilter
        etiqueta="Estado"
        valor={filtros.estado}
        opciones={[{ valor: '', texto: 'Todos' }, ...Object.entries(FILTRO_ESTADO).map(([valor, texto]) => ({ valor, texto }))]}
        onCambiar={(estado) => onCambiar({ estado })}
      />
      {esAdmin && <SellerFilter valor={filtros.vendedor} onCambiar={(vendedor) => onCambiar({ vendedor })} />}
      {hayFiltros && (
        <Button variante="fantasma" tamano="sm" icono={RotateCcw} onClick={onLimpiar} className="filtros-ventas__limpiar">
          Limpiar filtros
        </Button>
      )}
    </div>
  )
}
