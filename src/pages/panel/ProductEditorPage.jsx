import { useCallback, useEffect, useState } from 'react'
import { Link, useNavigate, useParams, useSearchParams } from 'react-router-dom'
import { ArrowLeft, Eye, PackageSearch, PackagePlus } from 'lucide-react'
import InventoryAdjustmentModal from '@/components/products/InventoryAdjustmentModal.jsx'
import InventoryBadge from '@/components/products/InventoryBadge.jsx'
import InventoryHistory from '@/components/products/InventoryHistory.jsx'
import ProductForm from '@/components/products/ProductForm.jsx'
import ProductGallery from '@/components/products/ProductGallery.jsx'
import ProductImageUploader from '@/components/products/ProductImageUploader.jsx'
import Alert from '@/components/ui/Alert.jsx'
import Badge from '@/components/ui/Badge.jsx'
import Button from '@/components/ui/Button.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { useDatos } from '@/hooks/useDatos.js'
import { useToast } from '@/hooks/useToast.js'
import { listMovimientos } from '@/services/inventoryService.js'
import { createProduct, getProduct, mensajeErrorProducto, updateProduct } from '@/services/productsService.js'
import { PATHS, rutaEditarProducto, rutaProducto } from '@/routes/paths.js'
import './ProductEditorPage.css'

const Volver = () => (
  <Link to={PATHS.productos} className="editor-producto__volver">
    <ArrowLeft size={16} aria-hidden="true" /> Volver a productos
  </Link>
)

/** /panel/productos/nuevo */
export function NewProductPage() {
  const { user, isAdmin } = useAuth()
  const { avisar } = useToast()
  const navigate = useNavigate()
  const [error, setError] = useState(null)

  const crear = async (datos) => {
    setError(null)
    try {
      // Un vendedor siempre crea a su nombre; la base rechaza cualquier otro dueño.
      const id = await createProduct(isAdmin ? datos.sellerId : user.id, datos)
      avisar('Producto creado. Ahora agrega sus fotos.', 'exito')
      navigate(`${rutaEditarProducto(id)}?creado=1#fotos`, { replace: true })
    } catch (e) {
      console.error(e)
      setError(mensajeErrorProducto(e))
      window.scrollTo({ top: 0, behavior: 'smooth' })
    }
  }

  return (
    <section className="editor-producto">
      <Volver />
      <PageHeader
        titulo="Nuevo producto"
        descripcion="Después de crearlo podrás agregar sus fotos y registrar movimientos de inventario."
      />
      <ProductForm eligeVendedor={isAdmin} onEnviar={crear} errorGeneral={error} />
    </section>
  )
}

/** /panel/productos/:id */
export default function ProductEditorPage() {
  const { id } = useParams()
  const [params] = useSearchParams()
  const { isAdmin } = useAuth()
  const { avisar } = useToast()
  const [error, setError] = useState(null)
  const [moviendo, setMoviendo] = useState(false)

  const producto = useDatos(useCallback(() => getProduct(id), [id]), [id], { conservar: true })
  const movimientos = useDatos(
    useCallback(() => listMovimientos({ productoId: id, limite: 200 }), [id]),
    [id, producto.datos?.stock],
  )

  // Tras crear el producto se llega con #fotos: desplazarse a la sección cuando cargue.
  const cargado = Boolean(producto.datos)
  useEffect(() => {
    if (!cargado || !window.location.hash) return
    document.getElementById(window.location.hash.slice(1))?.scrollIntoView({ block: 'start' })
  }, [cargado])

  if (producto.error) return <ErrorState onReintentar={producto.recargar} titulo="No se pudo cargar el producto" />
  if (producto.datos === undefined) return <LoadingState texto="Cargando producto…" />
  if (producto.datos === null)
    return (
      <section className="editor-producto">
        <Volver />
        <EmptyState icono={PackageSearch} titulo="Producto no encontrado">
          No existe o no tienes permiso para verlo.
        </EmptyState>
      </section>
    )

  const p = producto.datos

  const guardar = async (datos) => {
    setError(null)
    try {
      await updateProduct(p.id, datos)
      avisar('Cambios guardados.', 'exito')
      producto.recargar()
    } catch (e) {
      console.error(e)
      setError(mensajeErrorProducto(e))
    }
  }

  return (
    <section className="editor-producto">
      <Volver />
      <PageHeader
        titulo={p.nombre}
        descripcion={isAdmin ? `Vendedor: ${p.vendedor}` : undefined}
        acciones={
          p.activo && (
            <Button variante="contorno" icono={Eye} to={rutaProducto(p.id)} tamano="sm">
              Ver en la tienda
            </Button>
          )
        }
      >
        <div className="editor-producto__estado">
          {p.activo ? <Badge tono="exito">Publicado</Badge> : <Badge tono="neutro">Inactivo (oculto)</Badge>}
          <InventoryBadge stock={p.stock} minimo={p.minimo} conCantidad />
        </div>
      </PageHeader>

      {params.get('creado') && (
        <div className="editor-producto__aviso">
          <Alert tipo="exito" titulo="Producto creado">
            Agrega una o varias fotos: la primera será la principal en el catálogo.
          </Alert>
        </div>
      )}

      <nav className="editor-producto__indice" aria-label="Secciones del producto">
        <a href="#datos">Datos</a>
        <a href="#fotos">Fotos ({p.fotos.length})</a>
        <a href="#inventario">Inventario</a>
      </nav>

      <section id="datos" className="editor-producto__bloque" aria-labelledby="titulo-datos">
        <h2 id="titulo-datos">Datos del producto</h2>
        <ProductForm key={p.actualizado} producto={p} onEnviar={guardar} errorGeneral={error} />
      </section>

      <section id="fotos" className="editor-producto__bloque" aria-labelledby="titulo-fotos">
        <h2 id="titulo-fotos">Fotos</h2>
        <ProductGallery productoId={p.id} nombre={p.nombre} fotos={p.fotos} onCambio={producto.recargar} />
        <ProductImageUploader producto={p} fotos={p.fotos} onSubidas={producto.recargar} />
      </section>

      <section id="inventario" className="editor-producto__bloque" aria-labelledby="titulo-inventario">
        <div className="editor-producto__titulo-bloque">
          <h2 id="titulo-inventario">Inventario</h2>
          <Button icono={PackagePlus} onClick={() => setMoviendo(true)}>
            Registrar movimiento
          </Button>
        </div>
        <p className="texto-tenue">
          Stock actual: <strong>{p.stock}</strong> · Mínimo: {p.minimo}. El historial no se edita: para corregir un error
          registra un movimiento de corrección.
        </p>
        <InventoryHistory movimientos={movimientos} />
      </section>

      {moviendo && (
        <InventoryAdjustmentModal
          producto={{ id: p.id, nombre: p.nombre, stock: p.stock }}
          onCerrar={() => setMoviendo(false)}
          onHecho={() => {
            setMoviendo(false)
            avisar('Movimiento registrado.', 'exito')
            producto.recargar()
            movimientos.recargar()
          }}
        />
      )}
    </section>
  )
}
