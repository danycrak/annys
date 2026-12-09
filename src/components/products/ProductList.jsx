import { Boxes, Pencil, PackagePlus, Power, SearchX } from 'lucide-react'
import Badge from '@/components/ui/Badge.jsx'
import Button from '@/components/ui/Button.jsx'
import DataTable from '@/components/ui/DataTable.jsx'
import { EmptyState } from '@/components/ui/States.jsx'
import { rutaEditarProducto, PATHS } from '@/routes/paths.js'
import { formatearPrecio } from '@/utils/format.js'
import InventoryBadge from './InventoryBadge.jsx'
import ProductCard from './ProductCard.jsx'
import './ProductList.css'

/**
 * Lista de productos del panel (tabla en escritorio, tarjetas en celular).
 * onInventario(producto) abre el registro de movimiento; onCambiarEstado(producto) pide confirmación.
 */
export default function ProductList({ productos, esAdmin, hayFiltros, onInventario, onCambiarEstado }) {
  const columnas = [
    { clave: 'nombre', titulo: 'Producto', principal: true, render: (p) => <ProductCard producto={p} /> },
    { clave: 'categoria', titulo: 'Categoría', ocultarEnMovil: true },
    ...(esAdmin ? [{ clave: 'vendedor', titulo: 'Vendedor' }] : []),
    { clave: 'precio', titulo: 'Precio', alinear: 'derecha', render: (p) => formatearPrecio(p.precio) },
    { clave: 'costo', titulo: 'Costo', alinear: 'derecha', ocultarEnMovil: true, render: (p) => formatearPrecio(p.costo) },
    {
      clave: 'stock',
      titulo: 'Stock',
      alinear: 'derecha',
      render: (p) => (
        <span className="lista-productos__stock">
          <span className="cifra">{p.stock}</span>
          <InventoryBadge stock={p.stock} minimo={p.minimo} />
        </span>
      ),
    },
    {
      clave: 'activo',
      titulo: 'Estado',
      render: (p) => (p.activo ? <Badge tono="exito">Publicado</Badge> : <Badge tono="neutro">Inactivo</Badge>),
    },
    {
      clave: 'acciones',
      titulo: 'Acciones',
      render: (p) => (
        <span className="lista-productos__acciones">
          <Button variante="contorno" tamano="sm" icono={Pencil} to={rutaEditarProducto(p.id)} aria-label={`Editar ${p.nombre}`}>
            Editar
          </Button>
          <Button variante="contorno" tamano="sm" icono={PackagePlus} onClick={() => onInventario(p)} aria-label={`Inventario de ${p.nombre}`}>
            Inventario
          </Button>
          <Button
            variante="fantasma"
            tamano="sm"
            icono={Power}
            onClick={() => onCambiarEstado(p)}
            aria-label={`${p.activo ? 'Desactivar' : 'Activar'} ${p.nombre}`}
          >
            {p.activo ? 'Desactivar' : 'Activar'}
          </Button>
        </span>
      ),
    },
  ]

  return (
    <DataTable
      titulo="Productos"
      columnas={columnas}
      filas={productos}
      vacio={
        hayFiltros ? (
          <EmptyState icono={SearchX} titulo="Ningún producto coincide con los filtros" />
        ) : (
          <EmptyState
            icono={Boxes}
            titulo="Todavía no hay productos registrados"
            accion={<Button to={PATHS.nuevoProducto}>Crear el primer producto</Button>}
          >
            Registra tus productos con su precio, costo, stock y fotos.
          </EmptyState>
        )
      }
    />
  )
}
