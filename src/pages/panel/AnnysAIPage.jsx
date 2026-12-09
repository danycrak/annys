import { useCallback, useState } from 'react'
import { Sparkles } from 'lucide-react'
import AlertasInventario from '@/components/ai/AlertasInventario.jsx'
import AnalisisIA from '@/components/ai/AnalisisIA.jsx'
import ChatIA from '@/components/ai/ChatIA.jsx'
import HistorialIA from '@/components/ai/HistorialIA.jsx'
import SellerFilter from '@/components/panel/SellerFilter.jsx'
import PeriodFilter from '@/components/reports/PeriodFilter.jsx'
import Button from '@/components/ui/Button.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useAuth } from '@/hooks/useAuth.js'
import { useDatos } from '@/hooks/useDatos.js'
import { useFiltrosInforme } from '@/hooks/useFiltrosInforme.js'
import { alertasInventario, generarAnalisis, getUsoHoy } from '@/services/aiService.js'
import { getProductos } from '@/services/reportsService.js'
import { sumarDias, textoPeriodo } from '@/utils/periodos.js'
import '@/components/panel/PanelBloques.css'
import '@/components/panel/PanelFiltros.css'
import '@/components/ai/AnnysAI.css'

export default function AnnysAIPage() {
  const { esAdmin, preset, periodo, vendedorId, hoy, cambiar } = useFiltrosInforme()
  const { profile } = useAuth()
  const { desde, hasta } = periodo
  const [analisis, setAnalisis] = useState(null)
  const [estado, setEstado] = useState({ cargando: false, error: '' })
  const [version, setVersion] = useState(0) // historial: cambia con cada análisis
  const [versionUso, setVersionUso] = useState(0) // cuota: cambia con análisis y preguntas

  const clave = `${desde}|${hasta}|${vendedorId}`
  const [claveAnalisis, setClaveAnalisis] = useState(clave)
  if (claveAnalisis !== clave) {
    // Cambió el periodo o el vendedor: el análisis anterior ya no corresponde.
    setClaveAnalisis(clave)
    setAnalisis(null)
    setEstado({ cargando: false, error: '' })
  }

  const uso = useDatos(getUsoHoy, [versionUso])
  // Alertas con el estado ACTUAL del inventario (último año), sin importar el periodo elegido.
  const productos = useDatos(
    useCallback(() => getProductos({ desde: sumarDias(hoy, -365), hasta: hoy, vendedorId }), [hoy, vendedorId]),
    [hoy, vendedorId],
  )

  const analizar = async () => {
    setEstado({ cargando: true, error: '' })
    try {
      const r = await generarAnalisis({ desde, hasta, vendedorId })
      setAnalisis(r)
      setEstado({ cargando: false, error: '' })
    } catch (e) {
      setEstado({ cargando: false, error: e.message })
    } finally {
      setVersion((v) => v + 1)
      setVersionUso((v) => v + 1)
    }
  }

  const u = uso.datos
  const sinCuota = u && u.analysis_used >= u.analysis_limit
  const desactivada = u && !u.enabled
  const alcance = esAdmin ? (vendedorId ? 'Un vendedor' : 'Toda la tienda') : (profile?.full_name ?? 'Mis datos')

  return (
    <section>
      <PageHeader
        titulo="ANNYS AI"
        descripcion={`${textoPeriodo(periodo)} · ${alcance}`}
        acciones={
          <Button icono={Sparkles} onClick={analizar} cargando={estado.cargando} disabled={sinCuota || desactivada}>
            {analisis ? 'Generar de nuevo' : 'Generar análisis'}
          </Button>
        }
      />
      <div className="barra-filtros">
        <PeriodFilter preset={preset} periodo={periodo} hoy={hoy} onCambiar={cambiar} />
        {esAdmin && <SellerFilter valor={vendedorId} onCambiar={(v) => cambiar({ vendedor: v })} />}
      </div>

      <p className="ia-cuota" data-prueba="cuota">
        {u
          ? desactivada
            ? 'ANNYS AI está desactivado por el administrador.'
            : `Hoy: ${u.analysis_used} de ${u.analysis_limit} análisis y ${u.chat_used} de ${u.chat_limit} preguntas usadas.`
          : 'Consultando tu cuota…'}{' '}
        La IA interpreta las cifras calculadas por la base de datos; revisa siempre las cifras antes de decidir.
      </p>

      {estado.error && (
        <p className="ia-error" role="alert" data-prueba="error">
          {estado.error}
        </p>
      )}

      {estado.cargando ? (
        <LoadingState texto="ANNYS AI está analizando el periodo…" />
      ) : analisis?.sin_datos ? (
        <EmptyState titulo="No hay datos en este periodo">
          No hay ventas, gastos ni productos en el periodo elegido: la IA no tiene nada que analizar. No se gastó ninguna consulta.
        </EmptyState>
      ) : analisis ? (
        <AnalisisIA analisis={analisis} />
      ) : (
        <EmptyState icono={Sparkles} titulo="Genera un análisis del periodo">
          ANNYS AI resume tus ventas, utilidad y gastos, y propone acciones concretas. Tus datos no se mezclan con los de otros
          vendedores.
        </EmptyState>
      )}

      <div className="ia-columnas">
        {productos.error ? (
          <ErrorState compacto onReintentar={productos.recargar} titulo="No se pudieron cargar las alertas" />
        ) : productos.datos ? (
          <AlertasInventario alertas={alertasInventario(productos.datos)} mostrarVendedor={esAdmin && !vendedorId} />
        ) : (
          <LoadingState texto="Cargando alertas…" />
        )}
        <ChatIA
          key={clave}
          desde={desde}
          hasta={hasta}
          vendedorId={vendedorId}
          deshabilitado={Boolean(desactivada || (u && u.chat_used >= u.chat_limit))}
          onUsado={() => setVersionUso((v) => v + 1)}
        />
      </div>

      <HistorialIA esAdmin={esAdmin} version={version} />
    </section>
  )
}
