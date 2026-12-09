import { useCallback, useMemo, useState } from 'react'
import { Link } from 'react-router-dom'
import { Boxes, Coins, PackagePlus, PackageSearch, PackageX, TriangleAlert } from 'lucide-react'
import InventoryAdjustmentModal from '@/components/products/InventoryAdjustmentModal.jsx'
import InventoryHistory from '@/components/products/InventoryHistory.jsx'
import SellerFilter from '@/components/panel/SellerFilter.jsx'
import SelectFilter from '@/components/panel/SelectFilter.jsx'
import Button from '@/components/ui/Button.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import StatCard from '@/components/ui/StatCard.jsx'
import { EmptyState, ErrorState } from '@/components/ui/States.jsx'
import { useDatos } from '@/hooks/useDatos.js'
import { useFiltrosPanel } from '@/hooks/useFiltrosPanel.js'
import { useToast } from '@/hooks/useToast.js'
import { TIPOS_MOVIMIENTO, listMovimientos } from '@/services/inventoryService.js'
import { listPanelProducts } from '@/services/panelService.js'
import { formatearPrecio } from '@/utils/format.js'
import { PATHS } from '@/routes/paths.js'
import '@/components/panel/PanelFiltros.css'
import '@/components/ui/StatCard.css'

export default function InventoryPage() {
  const { esAdmin, vendedorId, params, cambiar } = useFiltrosPanel()
  const { avisar } = useToast()
  const tipo = TIPOS_MOVIMIENTO[params.get('tipo')] ? params.get('tipo') : ''
  const productoId = params.get('producto') ?? ''
  const [registrando, setRegistrando] = useState(false)

  const productos = useDatos(useCallback(() => listPanelProducts({ vendedorId }), [vendedorId]), [vendedorId])
  const movimientos = useDatos(
    useCallback(
      () => listMovimientos({ vendedorId, productoId: productoId || undefined, tipo: tipo || undefined, limite: 200 }),
      [vendedorId, productoId, tipo],
    ),
    [vendedorId, productoId, tipo],
  )
  const elegido = productos.datos?.find((p) => p.id === productoId) ?? null

  const resumen = useMemo(() => {
    if (!productos.datos) return null
    const activos = productos.datos.filter((p) => p.activo)
    return {
      unidades: activos.reduce((t, p) => t + p.stock, 0),
      valor: activos.reduce((t, p) => t + p.stock * p.costo, 0),
      bajo: activos.filter((p) => p.stockBajo && p.stock > 0).length,
      agotados: activos.filter((p) => p.stock === 0).length,
    }
  }, [productos.datos])

  return (
    <section>
      <PageHeader
        titulo="Inventario"
        descripcion="Existencias y movimientos. El stock solo cambia registrando un movimiento; el historial no se edita."
        acciones={
          <Button icono={PackagePlus} onClick={() => setRegistrando(true)} disabled={!elegido}>
            Registrar movimiento
          </Button>
        }
      >
        {!elegido && (
          <p className="texto-tenue" style={{ width: '100%', fontSize: 'var(--texto-sm)', margin: 0 }}>
            Elige un producto en el filtro «Producto» para registrar un movimiento.
          </p>
        )}
      </PageHeader>

      <div className="barra-filtros">
        <SelectFilter
          etiqueta="Producto"
          valor={productoId}
          opciones={[
            { valor: '', texto: 'Todos los productos' },
            ...(productos.datos ?? []).map((p) => ({
              valor: p.id,
              texto: `${p.nombre}${esAdmin && !vendedorId ? ` · ${p.vendedor}` : ''} (${p.stock})`,
            })),
          ]}
          onCambiar={(v) => cambiar({ producto: v })}
        />
        <SelectFilter
          etiqueta="Tipo de movimiento"
          valor={tipo}
          opciones={[{ valor: '', texto: 'Todos' }, ...Object.entries(TIPOS_MOVIMIENTO).map(([valor, t]) => ({ valor, texto: t.texto }))]}
          onCambiar={(v) => cambiar({ tipo: v })}
        />
        {esAdmin && <SellerFilter valor={vendedorId} onCambiar={(v) => cambiar({ vendedor: v, producto: '' })} />}
      </div>

      {productos.error ? (
        <ErrorState compacto onReintentar={productos.recargar} />
      ) : (
        <div className="indicadores">
          <StatCard icono={Boxes} titulo="Unidades en stock" valor={resumen ? String(resumen.unidades) : undefined} />
          <StatCard icono={Coins} titulo="Valor a costo" valor={resumen ? formatearPrecio(resumen.valor) : undefined} nota="Privado" />
          <StatCard
            icono={TriangleAlert}
            titulo="Stock bajo"
            valor={resumen ? String(resumen.bajo) : undefined}
            tono={resumen?.bajo ? 'aviso' : 'normal'}
            nota={resumen?.bajo ? <Link to={`${PATHS.productos}?estado=stock-bajo`}>Ver productos</Link> : undefined}
          />
          <StatCard
            icono={PackageX}
            titulo="Agotados"
            valor={resumen ? String(resumen.agotados) : undefined}
            tono={resumen?.agotados ? 'error' : 'normal'}
            nota="Ocultos en el catálogo"
          />
        </div>
      )}

      <h2 style={{ fontSize: 'var(--texto-lg)' }}>{elegido ? `Historial de «${elegido.nombre}»` : 'Últimos movimientos'}</h2>
      <InventoryHistory
        movimientos={movimientos}
        conProducto={!elegido}
        conVendedor={esAdmin}
        vacio={
          <EmptyState icono={PackageSearch} titulo="Sin movimientos de inventario">
            {tipo || elegido ? 'No hay movimientos con estos filtros.' : 'Aquí aparecerán las entradas, salidas, correcciones y ventas.'}
          </EmptyState>
        }
      />

      {registrando && elegido && (
        <InventoryAdjustmentModal
          producto={elegido}
          onCerrar={() => setRegistrando(false)}
          onHecho={() => {
            setRegistrando(false)
            avisar('Movimiento registrado.', 'exito')
            productos.recargar()
            movimientos.recargar()
          }}
        />
      )}
    </section>
  )
}
