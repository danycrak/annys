import { useCallback, useState } from 'react'
import { Link, useNavigate, useParams } from 'react-router-dom'
import { ArrowLeft, Download, FilePenLine, Printer } from 'lucide-react'
import ClosingSummary from '@/components/closings/ClosingSummary.jsx'
import EstadoCierre from '@/components/closings/EstadoCierre.jsx'
import Alert from '@/components/ui/Alert.jsx'
import Button from '@/components/ui/Button.jsx'
import FormField from '@/components/ui/FormField.jsx'
import Modal from '@/components/ui/Modal.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { useDatos } from '@/hooks/useDatos.js'
import { useToast } from '@/hooks/useToast.js'
import { PATHS, rutaCierre } from '@/routes/paths.js'
import { getCierre, mensajeErrorInforme, normalizarResumen, rectificarCierre } from '@/services/reportsService.js'
import { descargarCsv } from '@/utils/csv.js'
import { formatearFecha, formatearFechaHora, formatearMes } from '@/utils/fechas.js'
import { formatearPrecio } from '@/utils/format.js'
import '@/components/reports/Informes.css'

/** Cifras del cierre: snapshot v2 o, en cierres antiguos, las columnas de la fila. */
function cifras(c) {
  const s = normalizarResumen(c.snapshot ?? {})
  if (s.formula_version >= 2) return s
  return {
    ...s,
    net_sales: c.total_sales,
    gross_sales: c.total_sales,
    returns: 0,
    cost_of_sales: c.total_cost,
    gross_profit: c.gross_profit,
    expenses: c.total_expenses,
    result: c.net_profit,
    payments: c.amount_collected,
    collected: c.amount_collected,
    pending_at_period_end: c.amount_pending,
    completed_count: s.sales_count,
    discounts: s.total_discount,
    inventory: { value_at_cost: c.inventory_value, low_stock: s.products_low_stock },
    products: s.top_products?.map((p) => ({ ...p, cost: null, profit: null })) ?? [],
  }
}

function Rectificar({ cierre, onHecho }) {
  const [abierto, setAbierto] = useState(false)
  const [motivo, setMotivo] = useState('')
  const [error, setError] = useState(null)
  const [enviando, setEnviando] = useState(false)
  const valido = motivo.trim().length >= 10

  const enviar = async () => {
    if (!valido) {
      setError('Explica el motivo (al menos 10 caracteres).')
      return
    }
    setEnviando(true)
    setError(null)
    try {
      const nuevo = await rectificarCierre({ cierreId: cierre.id, motivo: motivo.trim() })
      setAbierto(false)
      onHecho(nuevo)
    } catch (e) {
      setError(mensajeErrorInforme(e))
    } finally {
      setEnviando(false)
    }
  }

  return (
    <>
      <Button variante="contorno" tamano="sm" icono={FilePenLine} onClick={() => setAbierto(true)}>
        Rectificar
      </Button>
      <Modal
        abierto={abierto}
        onCerrar={() => !enviando && setAbierto(false)}
        titulo="Rectificar cierre"
        pie={
          <>
            <Button variante="contorno" onClick={() => setAbierto(false)} disabled={enviando}>
              Cancelar
            </Button>
            <Button onClick={enviar} cargando={enviando}>
              Registrar rectificación
            </Button>
          </>
        }
      >
        <p>
          Se recalcularán las cifras del mes con los datos actuales y se guardará un <strong>cierre nuevo</strong>. El cierre
          original se conserva sin cambios y queda marcado como sustituido. El mes sigue cerrado.
        </p>
        <FormField
          as="textarea"
          etiqueta="Motivo de la rectificación"
          ayuda="Obligatorio, al menos 10 caracteres. Queda registrado en el historial."
          value={motivo}
          onChange={(e) => setMotivo(e.target.value)}
          maxLength={1000}
          rows={3}
          error={error}
        />
      </Modal>
    </>
  )
}

export default function ClosingDetailPage() {
  const { id } = useParams()
  const { isAdmin } = useAuth()
  const { avisar } = useToast()
  const navigate = useNavigate()
  const cierre = useDatos(useCallback(() => getCierre(id), [id]), [id])
  const [impreso] = useState(() => new Date().toISOString())
  const c = cierre.datos

  if (cierre.error) return <ErrorState onReintentar={cierre.recargar} titulo="No se pudo cargar el cierre" />
  if (c === undefined) return <LoadingState texto="Cargando el cierre…" />
  if (!c) {
    return (
      <EmptyState titulo="Cierre no encontrado" accion={<Button to={PATHS.cierres}>Ver cierres</Button>}>
        No existe o no tienes permiso para verlo.
      </EmptyState>
    )
  }

  const [a, m] = c.period_start.split('-').map(Number)
  const mes = formatearMes({ anio: a, mes: m })
  const f = cifras(c)

  const exportar = () => {
    const filas = [
      ['Mes', mes],
      ['Vendedor', c.vendedor?.full_name ?? ''],
      ['Tipo', c.closing_kind === 'rectification' ? 'Rectificación' : 'Normal'],
      ['Cerrado el', formatearFechaHora(c.closed_at)],
      ['Ventas netas', Number(c.total_sales)],
      ['Costo de ventas', Number(c.total_cost)],
      ['Ganancia bruta', Number(c.gross_profit)],
      ['Gastos', Number(c.total_expenses)],
      ['Resultado', Number(c.net_profit)],
      ['Pagos recibidos en el mes', Number(c.amount_collected)],
      ['Saldo pendiente al cierre', Number(c.amount_pending)],
      ['Valor del inventario a costo', Number(c.inventory_value)],
      ...(f.products ?? []).map((p) => [`Producto: ${p.product_name}`, `${p.units} u.`]),
    ]
    descargarCsv(
      `annys-cierre-${c.period_start.slice(0, 7)}-${(c.vendedor?.full_name ?? 'vendedor').replace(/[^a-zA-Z0-9]+/g, '-').toLowerCase()}.csv`,
      [
        { titulo: 'Concepto', valor: (x) => x[0] },
        { titulo: 'Valor', valor: (x) => x[1] },
      ],
      filas,
    )
  }

  return (
    <section>
      <div className="no-imprimir" style={{ marginBottom: 'var(--espacio-3)' }}>
        <Link to={PATHS.cierres} className="enlace-volver">
          <ArrowLeft size={16} aria-hidden="true" /> Cierres mensuales
        </Link>
      </div>
      <div className="cabecera-impresion">
        <strong>ANNYS – Tu bazar online</strong> · Informe de cierre mensual · impreso el {formatearFechaHora(impreso)}
      </div>
      <PageHeader
        titulo={`Cierre de ${mes}`}
        descripcion={`${c.vendedor?.full_name ?? ''} · del ${formatearFecha(c.period_start)} al ${formatearFecha(c.period_end)} · cerrado el ${formatearFechaHora(c.closed_at)}${c.responsable?.full_name ? ` por ${c.responsable.full_name}` : ''}`}
        acciones={
          <div className="acciones-informe no-imprimir">
            <Button variante="contorno" tamano="sm" icono={Download} onClick={exportar}>
              CSV
            </Button>
            <Button variante="contorno" tamano="sm" icono={Printer} onClick={() => window.print()}>
              Imprimir / PDF
            </Button>
            {isAdmin && !c.superseded_by && (
              <Rectificar
                cierre={c}
                onHecho={(nuevo) => {
                  avisar('Rectificación registrada. El cierre original se conserva.', 'exito')
                  navigate(rutaCierre(nuevo.id))
                }}
              />
            )}
          </div>
        }
      >
        <EstadoCierre c={c} />
      </PageHeader>

      {c.superseded_by && (
        <div style={{ marginBottom: 'var(--espacio-4)' }}>
          <Alert tipo="info" titulo="Este cierre fue rectificado">
            Se conserva como registro histórico. <Link to={rutaCierre(c.superseded_by)}>Ver el cierre vigente</Link>.
          </Alert>
        </div>
      )}
      {c.closing_kind === 'rectification' && (
        <div style={{ marginBottom: 'var(--espacio-4)' }}>
          <Alert tipo="aviso" titulo="Rectificación">
            Motivo: {c.rectification_reason}. <Link to={rutaCierre(c.rectifies_id)}>Ver el cierre original</Link>
            {f.previous && (
              <>
                {' '}
                (ventas netas antes {formatearPrecio(f.previous.total_sales)}, resultado antes{' '}
                {formatearPrecio(f.previous.net_profit)}).
              </>
            )}
          </Alert>
        </div>
      )}
      {!(f.formula_version >= 2) && (
        <div style={{ marginBottom: 'var(--espacio-4)' }}>
          <Alert tipo="info">Cierre anterior a la Fase 9: algunos detalles no se guardaron.</Alert>
        </div>
      )}

      <ClosingSummary f={f} />
    </section>
  )
}
