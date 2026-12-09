import { useCallback, useId, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { CalendarCheck, Eye, Lock } from 'lucide-react'
import ClosingSummary from '@/components/closings/ClosingSummary.jsx'
import EstadoCierre from '@/components/closings/EstadoCierre.jsx'
import SelectFilter from '@/components/panel/SelectFilter.jsx'
import SellerFilter from '@/components/panel/SellerFilter.jsx'
import ReportsNav from '@/components/reports/ReportsNav.jsx'
import Alert from '@/components/ui/Alert.jsx'
import Button from '@/components/ui/Button.jsx'
import DataTable from '@/components/ui/DataTable.jsx'
import Modal from '@/components/ui/Modal.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { useDatos } from '@/hooks/useDatos.js'
import { useFiltrosPanel } from '@/hooks/useFiltrosPanel.js'
import { useToast } from '@/hooks/useToast.js'
import { rutaCierre } from '@/routes/paths.js'
import { listSellers } from '@/services/panelService.js'
import { cerrarMes, listCierres, mensajeErrorInforme, previewCierre } from '@/services/reportsService.js'
import { aTextoMes, deTextoMes, formatearFechaHora, formatearMes, mesActual, mesAnterior } from '@/utils/fechas.js'
import { formatearPrecio } from '@/utils/format.js'
import '@/components/panel/PanelFiltros.css'
import '@/components/reports/Informes.css'

/** Formulario para elegir mes (y vendedor, si es admin) y ver la vista previa antes de cerrar. */
function NuevoCierre({ esAdmin, miId, onCerrado }) {
  const idMes = useId()
  const ultimo = mesAnterior(mesActual())
  const [mesTexto, setMesTexto] = useState(aTextoMes(ultimo))
  const [vendedor, setVendedor] = useState(miId)
  const [vista, setVista] = useState(null)
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState(null)
  const vendedores = useDatos(useCallback(() => (esAdmin ? listSellers() : Promise.resolve([])), [esAdmin]), [esAdmin])
  const periodo = deTextoMes(mesTexto)

  const verPrevia = async () => {
    if (!periodo) return
    setCargando(true)
    setError(null)
    try {
      setVista(await previewCierre({ ...periodo, vendedorId: vendedor }))
    } catch (e) {
      setError(mensajeErrorInforme(e))
    } finally {
      setCargando(false)
    }
  }

  const confirmar = async () => {
    setCargando(true)
    setError(null)
    try {
      const c = await cerrarMes({ ...periodo, vendedorId: vendedor })
      setVista(null)
      onCerrado(c)
    } catch (e) {
      setError(mensajeErrorInforme(e))
    } finally {
      setCargando(false)
    }
  }

  const nombre = vendedores.datos?.find((v) => v.id === vendedor)?.full_name

  return (
    <div className="bloque" style={{ marginBottom: 'var(--espacio-6)' }}>
      <div className="bloque__cabecera">
        <h2>Cerrar un mes</h2>
        <p className="texto-tenue">
          Al cerrar, las cifras quedan guardadas y ya no se pueden registrar ventas, gastos ni pagos con fechas de ese mes.
          Los saldos pendientes se podrán seguir cobrando con fecha actual.
        </p>
      </div>
      <div className="barra-filtros" style={{ marginBottom: 'var(--espacio-3)' }}>
        <div className="filtro">
          <label htmlFor={idMes} className="filtro__etiqueta">
            Mes a cerrar
          </label>
          <input
            id={idMes}
            type="month"
            className="filtro__control"
            value={mesTexto}
            max={aTextoMes(ultimo)}
            onChange={(e) => setMesTexto(e.target.value)}
          />
        </div>
        {esAdmin && (
          <SelectFilter
            etiqueta="Vendedor"
            valor={vendedor}
            opciones={(vendedores.datos ?? []).map((v) => ({ valor: v.id, texto: v.full_name + (v.active ? '' : ' (inactivo)') }))}
            onCambiar={setVendedor}
          />
        )}
        <div className="filtro" style={{ justifyContent: 'flex-end' }}>
          <Button icono={Eye} onClick={verPrevia} cargando={cargando && !vista} disabled={!periodo}>
            Ver vista previa
          </Button>
        </div>
      </div>
      {error && !vista && <Alert tipo="error">{error}</Alert>}

      <Modal
        abierto={Boolean(vista)}
        onCerrar={() => !cargando && setVista(null)}
        titulo={`Vista previa: ${periodo ? formatearMes(periodo) : ''}${esAdmin && nombre ? ` · ${nombre}` : ''}`}
        ancho="lg"
        pie={
          <>
            <Button variante="contorno" onClick={() => setVista(null)} disabled={cargando}>
              Cancelar
            </Button>
            {vista?.can_close && (
              <Button icono={Lock} onClick={confirmar} cargando={cargando}>
                Cerrar el mes
              </Button>
            )}
          </>
        }
      >
        {vista && (
          <>
            {error && <Alert tipo="error">{error}</Alert>}
            {vista.already_closed ? (
              <Alert tipo="info">Este mes ya está cerrado. Las cifras de abajo son las actuales, solo informativas.</Alert>
            ) : !vista.month_finished ? (
              <Alert tipo="aviso">Este mes todavía no termina: no se puede cerrar.</Alert>
            ) : (
              <Alert tipo="aviso" titulo="Revisa antes de confirmar">
                El cierre no se puede deshacer. Si después se detecta un error, solo el administrador puede registrar una
                rectificación (el cierre original se conserva).
              </Alert>
            )}
            <div style={{ marginTop: 'var(--espacio-4)' }}>
              <ClosingSummary f={vista} />
            </div>
          </>
        )}
      </Modal>
    </div>
  )
}

export default function ClosingsPage() {
  const { esAdmin, vendedorId, cambiar } = useFiltrosPanel()
  const { user } = useAuth()
  const { avisar } = useToast()
  const navigate = useNavigate()
  const cierres = useDatos(useCallback(() => listCierres({ vendedorId }), [vendedorId]), [vendedorId])

  return (
    <section>
      <PageHeader titulo="Cierres mensuales" descripcion="Resúmenes guardados de cada mes. Son definitivos y no se pueden editar." />
      <ReportsNav esAdmin={esAdmin} />

      <NuevoCierre
        esAdmin={esAdmin}
        miId={user?.id}
        onCerrado={(c) => {
          avisar('Mes cerrado. El resumen quedó guardado.', 'exito')
          navigate(rutaCierre(c.id))
        }}
      />

      <div className="bloque">
        <div className="bloque__cabecera">
          <h2>Historial de cierres</h2>
          {esAdmin && (
            <div style={{ minWidth: 220 }}>
              <SellerFilter valor={vendedorId} onCambiar={(v) => cambiar({ vendedor: v })} />
            </div>
          )}
        </div>
        {cierres.error ? (
          <ErrorState compacto onReintentar={cierres.recargar} />
        ) : cierres.datos === undefined ? (
          <LoadingState />
        ) : (
          <DataTable
            titulo="Cierres mensuales"
            filas={cierres.datos}
            columnas={[
              {
                clave: 'periodo',
                titulo: 'Mes',
                principal: true,
                render: (c) => {
                  const [a, m] = c.period_start.split('-').map(Number)
                  return (
                    <Button variante="fantasma" tamano="sm" to={rutaCierre(c.id)}>
                      {formatearMes({ anio: a, mes: m })}
                    </Button>
                  )
                },
              },
              ...(esAdmin ? [{ clave: 'vendedor', titulo: 'Vendedor', render: (c) => c.vendedor?.full_name ?? '—' }] : []),
              { clave: 'estado', titulo: 'Estado', render: (c) => <EstadoCierre c={c} /> },
              { clave: 'total_sales', titulo: 'Ventas netas', alinear: 'derecha', render: (c) => formatearPrecio(c.total_sales) },
              { clave: 'total_expenses', titulo: 'Gastos', alinear: 'derecha', ocultarEnMovil: true, render: (c) => formatearPrecio(c.total_expenses) },
              {
                clave: 'net_profit',
                titulo: 'Resultado',
                alinear: 'derecha',
                render: (c) => <span className={Number(c.net_profit) < 0 ? 'texto-error' : undefined}>{formatearPrecio(c.net_profit)}</span>,
              },
              { clave: 'closed_at', titulo: 'Cerrado', ocultarEnMovil: true, render: (c) => formatearFechaHora(c.closed_at) },
            ]}
            vacio={
              <EmptyState compacto icono={CalendarCheck} titulo="Todavía no hay meses cerrados">
                Elige un mes ya terminado arriba y revisa la vista previa antes de cerrarlo.
              </EmptyState>
            }
          />
        )}
      </div>
    </section>
  )
}
