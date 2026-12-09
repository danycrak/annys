import { useCallback, useMemo, useState } from 'react'
import { Plus } from 'lucide-react'
import InventoryAdjustmentModal from '@/components/products/InventoryAdjustmentModal.jsx'
import ProductFilters from '@/components/products/ProductFilters.jsx'
import ProductList from '@/components/products/ProductList.jsx'
import StockAlert from '@/components/products/StockAlert.jsx'
import Button from '@/components/ui/Button.jsx'
import ConfirmDialog from '@/components/ui/ConfirmDialog.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import { ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useDatos } from '@/hooks/useDatos.js'
import { useFiltrosPanel } from '@/hooks/useFiltrosPanel.js'
import { useToast } from '@/hooks/useToast.js'
import { listCategories } from '@/services/categoriesService.js'
import { listPanelProducts } from '@/services/panelService.js'
import { mensajeErrorProducto, setProductActive } from '@/services/productsService.js'
import { PATHS } from '@/routes/paths.js'
import { ESTADOS_PRODUCTO, ORDENES_PRODUCTO } from '@/utils/productos.js'
import '@/components/panel/PanelBloques.css'

export default function ProductsPage() {
  const { esAdmin, vendedorId, params, cambiar } = useFiltrosPanel()
  const { avisar } = useToast()
  const busqueda = params.get('q') ?? ''
  const estado = ESTADOS_PRODUCTO.some((e) => e.valor === params.get('estado')) ? params.get('estado') : 'todos'
  const orden = ORDENES_PRODUCTO.some((o) => o.valor === params.get('orden')) ? params.get('orden') : 'nombre'
  const categoriaId = params.get('categoria') ?? ''

  const [inventario, setInventario] = useState(null)
  const [cambioEstado, setCambioEstado] = useState(null)
  const [procesando, setProcesando] = useState(false)

  const categorias = useDatos(listCategories, [])
  const productos = useDatos(
    useCallback(
      () => listPanelProducts({ vendedorId, busqueda, categoriaId, estado }),
      [vendedorId, busqueda, categoriaId, estado],
    ),
    [vendedorId, busqueda, categoriaId, estado],
  )
  // El aviso de stock se calcula sobre todos los productos (sin filtros), para que no desaparezca al filtrar.
  const todos = useDatos(useCallback(() => listPanelProducts({ vendedorId }), [vendedorId]), [vendedorId])

  const ordenados = useMemo(() => {
    if (!productos.datos) return undefined
    const { comparar } = ORDENES_PRODUCTO.find((o) => o.valor === orden)
    return [...productos.datos].sort(comparar)
  }, [productos.datos, orden])

  const recargar = () => {
    productos.recargar()
    todos.recargar()
  }

  const confirmarEstado = async () => {
    const p = cambioEstado
    setProcesando(true)
    try {
      await setProductActive(p.id, !p.activo)
      avisar(p.activo ? `«${p.nombre}» desactivado: ya no se muestra en la tienda.` : `«${p.nombre}» publicado.`, 'exito')
      recargar()
    } catch (e) {
      console.error(e)
      avisar(mensajeErrorProducto(e), 'error')
    } finally {
      setProcesando(false)
      setCambioEstado(null)
    }
  }

  const hayFiltros = Boolean(busqueda || categoriaId || estado !== 'todos' || vendedorId)

  return (
    <section>
      <PageHeader
        titulo={esAdmin ? 'Productos' : 'Mis productos'}
        descripcion={
          esAdmin
            ? 'Productos de todos los vendedores. El costo y el margen son privados: el público nunca los ve.'
            : 'Tus productos con su costo y stock. El público solo ve el precio de venta.'
        }
        acciones={
          <Button icono={Plus} to={PATHS.nuevoProducto}>
            Nuevo producto
          </Button>
        }
      />

      <StockAlert productos={todos.datos} onVer={(e) => cambiar({ estado: e })} />

      <ProductFilters
        esAdmin={esAdmin}
        busqueda={busqueda}
        estado={estado}
        categoriaId={categoriaId}
        orden={orden}
        vendedorId={vendedorId}
        categorias={categorias.datos}
        onCambiar={cambiar}
      />

      {productos.error ? (
        <ErrorState onReintentar={productos.recargar} />
      ) : ordenados === undefined ? (
        <LoadingState texto="Cargando productos…" />
      ) : (
        <>
          <p className="texto-tenue" aria-live="polite" style={{ fontSize: 'var(--texto-sm)' }}>
            {ordenados.length} {ordenados.length === 1 ? 'producto' : 'productos'}
          </p>
          <ProductList
            productos={ordenados}
            esAdmin={esAdmin}
            hayFiltros={hayFiltros}
            onInventario={setInventario}
            onCambiarEstado={setCambioEstado}
          />
        </>
      )}

      {inventario && (
        <InventoryAdjustmentModal
          producto={inventario}
          onCerrar={() => setInventario(null)}
          onHecho={() => {
            setInventario(null)
            avisar('Movimiento registrado.', 'exito')
            recargar()
          }}
        />
      )}

      <ConfirmDialog
        abierto={Boolean(cambioEstado)}
        titulo={cambioEstado?.activo ? '¿Desactivar este producto?' : '¿Publicar este producto?'}
        textoConfirmar={cambioEstado?.activo ? 'Desactivar' : 'Publicar'}
        procesando={procesando}
        onConfirmar={confirmarEstado}
        onCancelar={() => setCambioEstado(null)}
      >
        <p>
          {cambioEstado?.activo
            ? `«${cambioEstado?.nombre}» dejará de mostrarse en la tienda. No se borra: su historial, ventas y fotos se conservan y puedes volver a publicarlo cuando quieras.`
            : `«${cambioEstado?.nombre}» volverá a mostrarse en la tienda${cambioEstado?.stock === 0 ? ' cuando tenga stock' : ''}.`}
        </p>
      </ConfirmDialog>
    </section>
  )
}
