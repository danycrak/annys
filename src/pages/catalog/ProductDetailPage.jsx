import { useCallback } from 'react'
import { Link, useParams } from 'react-router-dom'
import { ChevronRight, Link2, PackageX, Share2, Store } from 'lucide-react'
import ProductGallery from '@/components/catalog/ProductGallery.jsx'
import ProductGrid from '@/components/catalog/ProductGrid.jsx'
import WhatsAppButton from '@/components/catalog/WhatsAppButton.jsx'
import Badge from '@/components/ui/Badge.jsx'
import Button from '@/components/ui/Button.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useDatos } from '@/hooks/useDatos.js'
import { useMetadatos } from '@/hooks/useMetadatos.js'
import { enlaceProducto } from '@/components/catalog/whatsappMensaje.js'
import { useToast } from '@/hooks/useToast.js'
import { getCatalogProduct, listCatalogProductImages, listCatalogProducts } from '@/services/catalogService.js'
import { formatearPrecio } from '@/utils/format.js'
import { PATHS, rutaCatalogo, rutaProducto } from '@/routes/paths.js'
import './ProductDetailPage.css'

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

async function cargarProducto(id) {
  if (!UUID.test(id)) return null
  const [producto, imagenes] = await Promise.all([getCatalogProduct(id), listCatalogProductImages(id)])
  return producto ? { producto, imagenes } : null
}

function NoDisponible() {
  return (
    <div className="contenedor detalle detalle--vacio">
      <EmptyState
        icono={PackageX}
        titulo="Este producto no está disponible"
        accion={<Button to={PATHS.catalogo}>Ver productos disponibles</Button>}
      >
        Puede que el vendedor lo haya retirado del catálogo o que el enlace no sea correcto.
      </EmptyState>
    </div>
  )
}

function Relacionados({ producto }) {
  const { datos } = useDatos(
    useCallback(
      () => listCatalogProducts({ categoriaId: producto.categoriaId, excluirId: producto.id, limite: 4 }),
      [producto.categoriaId, producto.id],
    ),
    [producto.id],
  )
  if (!producto.categoriaId || !datos?.productos.length) return null
  return (
    <section className="detalle__relacionados" aria-labelledby="titulo-relacionados">
      <h2 id="titulo-relacionados">También te puede gustar</h2>
      <ProductGrid productos={datos.productos} etiqueta="Productos relacionados" />
    </section>
  )
}

export default function ProductDetailPage() {
  const { id } = useParams()
  const { avisar } = useToast()
  const { datos, error, recargar } = useDatos(useCallback(() => cargarProducto(id), [id]), [id])
  const producto = datos?.producto

  const portada = datos?.imagenes?.[0]?.url ?? producto?.imagen ?? null
  useMetadatos(
    producto
      ? {
          titulo: producto.nombre,
          descripcion: `${formatearPrecio(producto.precio)}${producto.disponible ? '' : ' · Agotado'} · ${
            producto.descripcion || `${producto.categoria}. Consulta por WhatsApp en ANNYS.`
          }`,
          ruta: rutaProducto(producto.id),
          imagen: portada,
          tipo: 'product',
          jsonLd: {
            '@context': 'https://schema.org',
            '@type': 'Product',
            name: producto.nombre,
            description: producto.descripcion || undefined,
            category: producto.categoria,
            image: (datos.imagenes ?? []).map((f) => f.url),
            url: enlaceProducto(producto.id),
            offers: {
              '@type': 'Offer',
              price: producto.precio.toFixed(2),
              priceCurrency: 'USD',
              availability: producto.disponible ? 'https://schema.org/InStock' : 'https://schema.org/OutOfStock',
              seller: { '@type': 'Organization', name: producto.vendedor },
            },
          },
        }
      : null,
  )

  if (error) {
    return (
      <div className="contenedor detalle detalle--vacio">
        <ErrorState onReintentar={recargar} titulo="No se pudo cargar el producto" />
      </div>
    )
  }
  if (datos === undefined) return <LoadingState texto="Cargando producto…" />
  // Inactivos: la vista no los devuelve. Agotados (Fase 7): se muestran marcados, nunca como disponibles.
  if (!producto) return <NoDisponible />

  const enlace = enlaceProducto(producto.id)
  const puedeCompartir = typeof navigator !== 'undefined' && typeof navigator.share === 'function'
  const copiarEnlace = async () => {
    try {
      await navigator.clipboard.writeText(enlace)
      avisar('Enlace copiado. Ya puedes compartirlo.', 'exito')
    } catch {
      avisar('No se pudo copiar el enlace. Cópialo desde la barra del navegador.', 'error')
    }
  }
  const compartir = async () => {
    try {
      await navigator.share({ title: producto.nombre, text: `${producto.nombre} en ANNYS`, url: enlace })
    } catch (e) {
      if (e?.name !== 'AbortError') copiarEnlace()
    }
  }

  return (
    <div className="contenedor detalle">
      <nav className="detalle__migas" aria-label="Ruta de navegación">
        <ol className="lista-limpia">
          <li>
            <Link to={PATHS.inicio}>Inicio</Link>
          </li>
          <li>
            <ChevronRight size={14} aria-hidden="true" />
            <Link to={PATHS.catalogo}>Catálogo</Link>
          </li>
          {producto.categoriaId && (
            <li>
              <ChevronRight size={14} aria-hidden="true" />
              <Link to={rutaCatalogo({ categoria: producto.categoriaId })}>{producto.categoria}</Link>
            </li>
          )}
          <li aria-current="page">
            <ChevronRight size={14} aria-hidden="true" />
            <span>{producto.nombre}</span>
          </li>
        </ol>
      </nav>

      <div className="detalle__rejilla">
        <ProductGallery imagenes={datos.imagenes} nombre={producto.nombre} />

        <div className="detalle__info">
          <div className="detalle__insignias">
            <Badge tono="marca">{producto.categoria}</Badge>
            {producto.disponible ? <Badge tono="exito">Disponible</Badge> : <Badge tono="error">Agotado</Badge>}
          </div>
          <h1>{producto.nombre}</h1>
          <p className="detalle__precio cifra">{formatearPrecio(producto.precio)}</p>
          {!producto.disponible && (
            <p className="detalle__agotado" role="status">
              Este producto está agotado por ahora. Puedes preguntarle al vendedor si volverá a estar disponible.
            </p>
          )}

          <div className="detalle__vendedor">
            <span className="detalle__vendedor-icono" aria-hidden="true">
              <Store size={20} />
            </span>
            <div>
              <span className="texto-tenue">Lo vende</span>
              <strong>{producto.vendedor}</strong>
              <Link to={rutaCatalogo({ vendedor: producto.vendedorId })} className="detalle__vendedor-enlace">
                Ver todos sus productos
              </Link>
            </div>
          </div>

          <div className="detalle__acciones">
            <WhatsAppButton producto={producto} bloque />
            {puedeCompartir ? (
              <Button variante="contorno" icono={Share2} onClick={compartir} bloque>
                Compartir
              </Button>
            ) : (
              <Button variante="contorno" icono={Link2} onClick={copiarEnlace} bloque>
                Copiar enlace
              </Button>
            )}
          </div>
          <p className="detalle__nota texto-tenue">
            Al escribir por WhatsApp se envía un mensaje con el nombre, el precio y el enlace de este producto. Es una
            consulta: el pago y la entrega se acuerdan directamente con el vendedor.
          </p>

          <section className="detalle__descripcion" aria-labelledby="titulo-descripcion">
            <h2 id="titulo-descripcion">Descripción</h2>
            {producto.descripcion ? (
              <p className="detalle__texto">{producto.descripcion}</p>
            ) : (
              <p className="texto-tenue">El vendedor todavía no agregó una descripción. Consúltale por WhatsApp.</p>
            )}
          </section>
        </div>
      </div>

      <Relacionados producto={producto} />
    </div>
  )
}
