import { useCallback, useState } from 'react'
import { Lock, Pencil, Plus, Trash2, Wallet } from 'lucide-react'
import ExpenseForm from '@/components/expenses/ExpenseForm.jsx'
import MonthPicker from '@/components/panel/MonthPicker.jsx'
import SellerFilter from '@/components/panel/SellerFilter.jsx'
import Alert from '@/components/ui/Alert.jsx'
import Button from '@/components/ui/Button.jsx'
import ConfirmDialog from '@/components/ui/ConfirmDialog.jsx'
import DataTable from '@/components/ui/DataTable.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import StatCard from '@/components/ui/StatCard.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { useDatos } from '@/hooks/useDatos.js'
import { useFiltrosPanel } from '@/hooks/useFiltrosPanel.js'
import { useToast } from '@/hooks/useToast.js'
import { METODOS_GASTO, eliminarGasto, mensajeErrorGasto } from '@/services/expensesService.js'
import { listExpenses, listSellers, mesesCerrados } from '@/services/panelService.js'
import { formatearFecha, formatearMes, periodoMes } from '@/utils/fechas.js'
import { formatearPrecio } from '@/utils/format.js'
import '@/components/panel/PanelFiltros.css'
import '@/components/ui/StatCard.css'
import './ExpensesPage.css'

export default function ExpensesPage() {
  const { esAdmin, vendedorId, periodo, cambiar, cambiarPeriodo } = useFiltrosPanel()
  const { user } = useAuth()
  const { avisar } = useToast()
  const { anio, mes } = periodo
  const [formulario, setFormulario] = useState(null) // { gasto } | null
  const [borrar, setBorrar] = useState(null)
  const [borrando, setBorrando] = useState(false)

  const datos = useDatos(
    useCallback(
      () =>
        Promise.all([
          listExpenses({ vendedorId, anio, mes }),
          mesesCerrados({ desdeFecha: periodoMes(anio, mes).desdeFecha }),
          esAdmin ? listSellers() : Promise.resolve([]),
        ]),
      [vendedorId, anio, mes, esAdmin],
    ),
    [vendedorId, anio, mes, esAdmin],
  )
  const [gastos, cerrados, vendedores] = datos.datos ?? []
  const total = gastos?.reduce((t, g) => t + g.amount, 0) ?? 0
  const cerrado = (sellerId) => cerrados?.has(sellerId)
  const miMesCerrado = cerrado(vendedorId || user?.id)

  const confirmarBorrado = async () => {
    setBorrando(true)
    try {
      await eliminarGasto(borrar.id)
      avisar('Gasto eliminado.', 'exito')
      setBorrar(null)
      datos.recargar()
    } catch (e) {
      avisar(mensajeErrorGasto(e), 'error')
    } finally {
      setBorrando(false)
    }
  }

  return (
    <section>
      <PageHeader
        titulo="Gastos"
        descripcion={`Gastos de ${formatearMes(periodo)}. Son privados de cada vendedor${esAdmin ? '; tú ves los de todos' : ''}.`}
        acciones={
          <Button icono={Plus} onClick={() => setFormulario({ gasto: null })}>
            Nuevo gasto
          </Button>
        }
      />

      <div className="barra-filtros">
        <MonthPicker periodo={periodo} onCambiar={cambiarPeriodo} />
        {esAdmin && <SellerFilter valor={vendedorId} onCambiar={(v) => cambiar({ vendedor: v })} />}
      </div>

      {miMesCerrado && (
        <div style={{ marginBottom: 'var(--espacio-4)' }}>
          <Alert tipo="info" titulo="Mes cerrado">
            Los gastos de {formatearMes(periodo)} ya no se pueden crear, editar ni eliminar.
          </Alert>
        </div>
      )}

      {datos.error ? (
        <ErrorState onReintentar={datos.recargar} />
      ) : gastos === undefined ? (
        <LoadingState texto="Cargando gastos…" />
      ) : (
        <>
          <div className="indicadores">
            <StatCard
              icono={Wallet}
              titulo="Total del mes"
              valor={formatearPrecio(total)}
              nota={`${gastos.length} ${gastos.length === 1 ? 'registro' : 'registros'}`}
            />
          </div>
          <DataTable
            titulo="Gastos"
            filas={gastos}
            columnas={[
              { clave: 'description', titulo: 'Descripción', principal: true },
              { clave: 'expense_date', titulo: 'Fecha', render: (g) => formatearFecha(g.expense_date) },
              { clave: 'expense_category', titulo: 'Categoría', render: (g) => g.expense_category || 'Sin categoría' },
              {
                clave: 'payment_method',
                titulo: 'Pago',
                ocultarEnMovil: true,
                render: (g) => METODOS_GASTO[g.payment_method] ?? g.payment_method ?? '—',
              },
              ...(esAdmin ? [{ clave: 'vendedor', titulo: 'Vendedor', render: (g) => g.vendedor?.full_name ?? '—' }] : []),
              { clave: 'amount', titulo: 'Monto', alinear: 'derecha', render: (g) => formatearPrecio(g.amount) },
              {
                clave: 'acciones',
                titulo: 'Acciones',
                render: (g) =>
                  cerrado(g.seller_id) ? (
                    <span className="texto-tenue gasto-cerrado">
                      <Lock size={14} aria-hidden="true" /> Mes cerrado
                    </span>
                  ) : (
                    <span className="acciones-gasto">
                      <Button variante="fantasma" tamano="sm" icono={Pencil} soloIcono onClick={() => setFormulario({ gasto: g })}>
                        {`Editar ${g.description}`}
                      </Button>
                      <Button variante="fantasma" tamano="sm" icono={Trash2} soloIcono onClick={() => setBorrar(g)}>
                        {`Eliminar ${g.description}`}
                      </Button>
                    </span>
                  ),
              },
            ]}
            vacio={
              <EmptyState
                icono={Wallet}
                titulo={`Sin gastos en ${formatearMes(periodo)}`}
                accion={
                  !miMesCerrado && (
                    <Button icono={Plus} onClick={() => setFormulario({ gasto: null })}>
                      Registrar un gasto
                    </Button>
                  )
                }
              >
                Registra transporte, publicidad, empaques, servicios o comisiones para calcular tu resultado real.
              </EmptyState>
            }
          />
        </>
      )}

      {formulario && (
        <ExpenseForm
          abierto
          gasto={formulario.gasto}
          miId={user?.id}
          vendedores={esAdmin ? (vendedores ?? []).filter((v) => v.active) : null}
          onCerrar={() => setFormulario(null)}
          onGuardado={(texto) => {
            avisar(texto, 'exito')
            setFormulario(null)
            datos.recargar()
          }}
        />
      )}

      <ConfirmDialog
        abierto={Boolean(borrar)}
        titulo="¿Eliminar este gasto?"
        textoConfirmar="Eliminar"
        peligro
        procesando={borrando}
        onConfirmar={confirmarBorrado}
        onCancelar={() => setBorrar(null)}
      >
        <p>
          «{borrar?.description}» por {formatearPrecio(borrar?.amount)}. Queda constancia en la bitácora de auditoría, pero el
          gasto dejará de contar en los informes.
        </p>
      </ConfirmDialog>
    </section>
  )
}
