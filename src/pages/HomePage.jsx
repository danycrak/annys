import { useCallback } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { ArrowRight, MessageCircle, PackageSearch, Search, ShieldCheck, Store } from 'lucide-react'
import Logo from '@/components/layout/Logo.jsx'
import SearchBar from '@/components/ui/SearchBar.jsx'
import Button from '@/components/ui/Button.jsx'
import { EmptyState, ErrorState, Skeleton } from '@/components/ui/States.jsx'
import CategoryCard from '@/components/catalog/CategoryCard.jsx'
import ProductGrid from '@/components/catalog/ProductGrid.jsx'
import { BRAND } from '@/config/brand.js'
import { useDatos } from '@/hooks/useDatos.js'
import { useCategorias } from '@/hooks/useCategorias.js'
import { listCatalogProducts, listSellerContacts } from '@/services/catalogService.js'
import { useMetadatos } from '@/hooks/useMetadatos.js'
import { PATHS, rutaCatalogo } from '@/routes/paths.js'
import './HomePage.css'

function EncabezadoSeccion({ id, titulo, descripcion, enlace }) {
  return (
    <div className="inicio-seccion__cabecera">
      <div>
        <h2 id={id}>{titulo}</h2>
        {descripcion && <p className="texto-tenue">{descripcion}</p>}
      </div>
      {enlace && (
        <Link to={enlace.to} className="inicio-seccion__ver">
          {enlace.texto} <ArrowRight size={16} aria-hidden="true" />
        </Link>
      )}
    </div>
  )
}

const PASOS = [
  { icono: Search, titulo: 'Elige', texto: 'Explora el catálogo y encuentra lo que te gusta.' },
  { icono: MessageCircle, titulo: 'Consulta', texto: 'Escribe por WhatsApp directamente a quien lo vende.' },
  { icono: ShieldCheck, titulo: 'Recibe', texto: 'Acuerda el pago y la entrega con el vendedor.' },
]

export default function HomePage() {
  const navigate = useNavigate()

  const { activas, error: errorCategorias, recargar: recargarCategorias } = useCategorias()
  const categorias = { datos: activas, error: errorCategorias, recargar: recargarCategorias }
  const destacados = useDatos(
    useCallback(() => listCatalogProducts({ destacados: true, limite: 4 }), []),
    [],
  )
  const recientes = useDatos(
    useCallback(() => listCatalogProducts({ limite: 12 }), []),
    [],
  )

  const vendedores = useDatos(listSellerContacts, [])
  useMetadatos({ ruta: '/' })

  const sinProductos = recientes.datos?.total === 0
  const hayDestacados = (destacados.datos?.productos.length ?? 0) > 0

  return (
    <>
      <section className="inicio-hero" aria-labelledby="inicio-titulo">
        <div className="contenedor inicio-hero__barra">
          <h1 id="inicio-titulo" className="inicio-hero__titulo">
            <span className="texto-acento">{BRAND.eslogan}</span>
          </h1>
          <SearchBar
            tamano="lg"
            placeholder="¿Qué estás buscando?"
            onBuscar={(q) => navigate(rutaCatalogo({ q }))}
          />
        </div>
      </section>

      {hayDestacados && (
        <section className="contenedor inicio-seccion" aria-labelledby="titulo-destacados">
          <EncabezadoSeccion
            id="titulo-destacados"
            titulo="Destacados"
            enlace={{ to: PATHS.catalogo, texto: 'Ver todo' }}
          />
          <ProductGrid productos={destacados.datos.productos} etiqueta="Productos destacados" />
        </section>
      )}

      <section className="contenedor inicio-seccion" aria-labelledby="titulo-recientes">
        <EncabezadoSeccion
          id="titulo-recientes"
          titulo="Recién llegados"
          enlace={sinProductos ? undefined : { to: PATHS.catalogo, texto: 'Ver catálogo completo' }}
        />
        <ProductGrid
          productos={recientes.datos?.productos ?? (recientes.error ? [] : null)}
          error={recientes.error}
          onReintentar={recientes.recargar}
          etiqueta="Productos recientes"
          vacio={
            <EmptyState icono={PackageSearch} titulo="Pronto verás aquí nuestros productos">
              Los vendedores de ANNYS están preparando su catálogo. Vuelve en unos días.
            </EmptyState>
          }
        />
        {!sinProductos && (
          <div className="inicio-seccion__mas">
            <Button to={PATHS.catalogo} variante="contorno" icono={PackageSearch}>
              Ver el catálogo
            </Button>
          </div>
        )}
      </section>

      <section className="contenedor inicio-seccion" aria-labelledby="titulo-categorias">
        <EncabezadoSeccion id="titulo-categorias" titulo="Categorías" />
        {categorias.error ? (
          <ErrorState compacto onReintentar={categorias.recargar} titulo="No se pudieron cargar las categorías" />
        ) : categorias.datos === undefined ? (
          <ul className="inicio-categorias lista-limpia" aria-hidden="true">
            {[1, 2, 3].map((i) => (
              <li key={i}>
                <Skeleton alto="148px" className="inicio-categorias__esqueleto" />
              </li>
            ))}
          </ul>
        ) : categorias.datos.length === 0 ? (
          <EmptyState compacto titulo="Aún no hay categorías publicadas" />
        ) : (
          <ul className="inicio-categorias lista-limpia">
            {categorias.datos.map((c) => (
              <li key={c.id}>
                <CategoryCard categoria={c} />
              </li>
            ))}
          </ul>
        )}
      </section>

      {(vendedores.datos?.length ?? 0) > 0 && (
        <section className="contenedor inicio-seccion" aria-labelledby="titulo-vendedores">
          <EncabezadoSeccion
            id="titulo-vendedores"
            titulo="Nuestros vendedores"
            descripcion="Cada producto lo vende una persona real: le escribes directamente."
          />
          <ul className="inicio-vendedores lista-limpia">
            {vendedores.datos.map((v) => (
              <li key={v.id} className="inicio-vendedor">
                <span className="inicio-vendedor__inicial" aria-hidden="true">
                  {v.full_name.trim().charAt(0).toUpperCase() || <Store size={20} />}
                </span>
                <div className="inicio-vendedor__datos">
                  <strong>{v.full_name}</strong>
                  {v.categories.length > 0 && <span className="texto-tenue">{v.categories.join(' · ')}</span>}
                </div>
                <Link to={rutaCatalogo({ vendedor: v.id })} className="inicio-vendedor__enlace">
                  Ver productos<span className="solo-lectores"> de {v.full_name}</span>
                  <ArrowRight size={16} aria-hidden="true" />
                </Link>
              </li>
            ))}
          </ul>
        </section>
      )}

      <section className="inicio-promo" aria-labelledby="titulo-como-comprar">
        <div className="contenedor">
          <div className="inicio-promo__marca">
            <span className="inicio-hero__circulo" aria-hidden="true">
              <Logo tamano={120} enlace={false} />
            </span>
            <p className="inicio-promo__descripcion">
              Tecnología, bolsos, accesorios y joyería de vendedores de confianza. Elige tu producto y habla
              directamente con quien lo vende.
            </p>
          </div>
          <h2 id="titulo-como-comprar">Comprar en ANNYS es fácil</h2>
          <ol className="inicio-promo__pasos lista-limpia">
            {PASOS.map(({ icono: Icono, titulo, texto }, i) => (
              <li key={titulo} className="inicio-promo__paso">
                <span className="inicio-promo__numero" aria-hidden="true">
                  <Icono size={22} />
                </span>
                <div>
                  <strong>
                    {i + 1}. {titulo}
                  </strong>
                  <p>{texto}</p>
                </div>
              </li>
            ))}
          </ol>
          <p className="inicio-promo__nota">Sin registrarte y sin pagos en línea: tratas directo con el vendedor.</p>
        </div>
      </section>
    </>
  )
}
