import SellerFilter from '@/components/panel/SellerFilter.jsx'
import SelectFilter from '@/components/panel/SelectFilter.jsx'
import SearchBar from '@/components/ui/SearchBar.jsx'
import { ESTADOS_PRODUCTO, ORDENES_PRODUCTO } from '@/utils/productos.js'
import '@/components/panel/PanelFiltros.css'

/**
 * Filtros de la lista de productos del panel. Los valores viven en la URL (useFiltrosPanel).
 * categorias: todas las categorías (las inactivas se marcan). El filtro de vendedor solo lo ve el admin.
 */
export default function ProductFilters({ esAdmin, busqueda, estado, categoriaId, orden, vendedorId, categorias, onCambiar }) {
  return (
    <div className="barra-filtros">
      <SearchBar
        key={busqueda}
        valorInicial={busqueda}
        onBuscar={(q) => onCambiar({ q })}
        placeholder="Buscar por nombre"
        etiqueta="Buscar productos por nombre"
      />
      <SelectFilter
        etiqueta="Estado"
        valor={estado}
        opciones={ESTADOS_PRODUCTO}
        onCambiar={(v) => onCambiar({ estado: v === 'todos' ? '' : v })}
      />
      <SelectFilter
        etiqueta="Categoría"
        valor={categoriaId}
        opciones={[
          { valor: '', texto: 'Todas' },
          ...(categorias ?? []).map((c) => ({ valor: c.id, texto: c.active ? c.name : `${c.name} (inactiva)` })),
        ]}
        onCambiar={(v) => onCambiar({ categoria: v })}
      />
      <SelectFilter
        etiqueta="Ordenar por"
        valor={orden}
        opciones={ORDENES_PRODUCTO}
        onCambiar={(v) => onCambiar({ orden: v === 'nombre' ? '' : v })}
      />
      {esAdmin && <SellerFilter valor={vendedorId} onCambiar={(v) => onCambiar({ vendedor: v })} />}
    </div>
  )
}
