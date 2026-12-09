import { useEffect, useState } from 'react'
import { useSearchParams } from 'react-router-dom'
import { SearchX } from 'lucide-react'
import FilterBar from '@/components/catalog/FilterBar.jsx'
import ProductGrid from '@/components/catalog/ProductGrid.jsx'
import Button from '@/components/ui/Button.jsx'
import SearchBar from '@/components/ui/SearchBar.jsx'
import { EmptyState } from '@/components/ui/States.jsx'
import { useDatos } from '@/hooks/useDatos.js'
import { useCategorias } from '@/hooks/useCategorias.js'
import { DISPONIBILIDAD, ORDENES, aPrecio, listCatalogProducts, listSellerContacts } from '@/services/catalogService.js'
import { useMetadatos } from '@/hooks/useMetadatos.js'
import './CatalogPage.css'

const POR_PAGINA = 24

export default function CatalogPage() {
  const [params, setParams] = useSearchParams()
  const q = params.get('q') ?? ''
  const categoriaId = params.get('categoria') ?? ''
  const vendedorId = params.get('vendedor') ?? ''
  const orden = ORDENES[params.get('orden')] ? params.get('orden') : 'novedades'
  const disponibilidad = DISPONIBILIDAD[params.get('disponibilidad')] ? params.get('disponibilidad') : 'disponibles'
  const precioMin = aPrecio(params.get('min')) === null ? '' : String(aPrecio(params.get('min')))
  const precioMax = aPrecio(params.get('max')) === null ? '' : String(aPrecio(params.get('max')))
  const filtros = { busqueda: q, categoriaId, vendedorId, orden, disponibilidad, precioMin, precioMax }

  const { activas, error: errorCategorias, recargar: recargarCategorias } = useCategorias()
  const categorias = { datos: activas, error: errorCategorias, recargar: recargarCategorias }
  const vendedores = useDatos(listSellerContacts, [])
  const [intento, setIntento] = useState(0)
  const clave = JSON.stringify([filtros, intento])
  const [resultado, setResultado] = useState({ clave: null, productos: null, total: null, error: null })
  const [cargandoMas, setCargandoMas] = useState(false)

  // Primera página cada vez que cambian los filtros (la clave los resume).
  useEffect(() => {
    let vigente = true
    listCatalogProducts({ ...filtros, limite: POR_PAGINA })
      .then(({ productos, total }) => vigente && setResultado({ clave, productos, total, error: null }))
      .catch((error) => vigente && setResultado({ clave, productos: null, total: null, error }))
    return () => {
      vigente = false
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [clave])

  const actual = resultado.clave === clave
  const estado = actual ? resultado : { productos: null, total: null, error: null }

  const cargarMas = async () => {
    setCargandoMas(true)
    try {
      const { productos } = await listCatalogProducts({
        ...filtros,
        limite: POR_PAGINA,
        desde: estado.productos.length,
      })
      setResultado((r) => (r.clave === clave ? { ...r, productos: [...r.productos, ...productos] } : r))
    } catch (error) {
      console.error(error)
    } finally {
      setCargandoMas(false)
    }
  }

  const cambiar = (cambios) => {
    const nuevos = new URLSearchParams(params)
    for (const [clave, valor] of Object.entries(cambios)) {
      if (valor && !(clave === 'orden' && valor === 'novedades')) nuevos.set(clave, valor)
      else nuevos.delete(clave)
    }
    setParams(nuevos)
  }

  const categoria = categorias.datos?.find((c) => c.id === categoriaId)
  const vendedor = vendedores.datos?.find((v) => v.id === vendedorId)
  const categoriaNoDisponible = Boolean(categoriaId && categorias.datos && !categoria)
  const titulo = q
    ? `Resultados para “${q}”`
    : (categoria?.name ??
      (categoriaNoDisponible ? 'Categoría no disponible' : vendedor ? `Productos de ${vendedor.full_name}` : 'Catálogo'))
  const hayFiltros = Boolean(q || categoriaId || vendedorId || precioMin || precioMax || disponibilidad !== 'disponibles')
  const limpiar = () => setParams(orden === 'novedades' ? {} : { orden })
  const quedanMas = estado.productos && estado.total > estado.productos.length
  useMetadatos({
    titulo: categoriaNoDisponible ? 'Catálogo' : titulo,
    descripcion: categoria?.description || 'Catálogo de ANNYS: tecnología, bolsos, accesorios y joyería. Consulta por WhatsApp directamente al vendedor.',
    ruta: categoria ? `/catalogo?categoria=${categoria.id}` : '/catalogo',
  })

  return (
    <div className="contenedor catalogo">
      <header className="catalogo__cabecera">
        <h1>{titulo}</h1>
        <p className="texto-tenue">
          {categoria?.description ?? 'Todos los productos disponibles de los vendedores de ANNYS.'}
        </p>
        <SearchBar key={q} valorInicial={q} onBuscar={(texto) => cambiar({ q: texto })} className="catalogo__buscador" />
      </header>

      <FilterBar
        categorias={categorias.datos ?? []}
        vendedores={vendedores.datos ?? []}
        categoriaId={categoriaId}
        vendedorId={vendedorId}
        orden={orden}
        disponibilidad={disponibilidad}
        precioMin={precioMin}
        precioMax={precioMax}
        total={estado.total}
        onCambiar={cambiar}
        onLimpiar={limpiar}
        hayFiltros={hayFiltros}
      />

      <ProductGrid
        productos={estado.productos}
        error={estado.error}
        onReintentar={() => setIntento((n) => n + 1)}
        etiqueta={titulo}
        vacio={
          hayFiltros ? (
            <EmptyState
              icono={SearchX}
              titulo={
                categoriaNoDisponible
                  ? 'Esta categoría no está disponible'
                  : categoria && !q && !vendedorId
                    ? `Aún no hay productos en ${categoria.name}`
                    : 'No encontramos productos con esos filtros'
              }
              accion={
                <Button variante="contorno" tamano="sm" onClick={limpiar}>
                  Limpiar filtros
                </Button>
              }
            >
              {categoria && !q && !vendedorId
                ? 'Pronto habrá novedades. Mientras tanto, mira el resto del catálogo.'
                : 'Prueba con otra palabra, otro rango de precio o elige otra categoría.'}
            </EmptyState>
          ) : undefined
        }
      />

      {quedanMas && (
        <div className="catalogo__mas">
          <Button variante="contorno" onClick={cargarMas} cargando={cargandoMas}>
            Ver más productos
          </Button>
          <p className="texto-tenue">
            Mostrando {estado.productos.length} de {estado.total}
          </p>
        </div>
      )}
    </div>
  )
}
