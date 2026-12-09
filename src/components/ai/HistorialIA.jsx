import { useCallback, useId, useState } from 'react'
import { Check, EyeOff, RotateCcw } from 'lucide-react'
import Badge from '@/components/ui/Badge.jsx'
import Button from '@/components/ui/Button.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useDatos } from '@/hooks/useDatos.js'
import { useToast } from '@/hooks/useToast.js'
import { TIPOS_INSIGHT, descartar, listHistorial, marcarLeido } from '@/services/aiService.js'
import { formatearFecha, formatearFechaHora } from '@/utils/fechas.js'
import { prioridad } from './prioridad.js'

/** Historial de análisis guardados en ai_insights (se ocultan a los 90 días). */
export default function HistorialIA({ esAdmin, version }) {
  const id = useId()
  const [tipo, setTipo] = useState('')
  const [verDescartados, setVerDescartados] = useState(false)
  const [ocupado, setOcupado] = useState(null)
  const { avisar } = useToast()
  const h = useDatos(
    useCallback(() => listHistorial({ tipo, verDescartados }), [tipo, verDescartados]),
    [tipo, verDescartados, version],
    { conservar: true },
  )

  const accion = async (fn, item, valor, texto) => {
    setOcupado(item.id)
    try {
      await fn(item.id, valor)
      h.recargar()
      if (texto) avisar(texto, 'exito')
    } catch {
      avisar('No se pudo actualizar. Intenta de nuevo.', 'error')
    } finally {
      setOcupado(null)
    }
  }

  return (
    <section className="bloque" aria-labelledby={`${id}-t`} data-prueba="historial">
      <div className="bloque__cabecera">
        <h2 id={`${id}-t`}>Historial</h2>
        <p>Análisis anteriores. Se conservan 90 días.</p>
      </div>
      <div className="ia-historial__filtros">
        <label>
          Tipo{' '}
          <select value={tipo} onChange={(e) => setTipo(e.target.value)}>
            <option value="">Todos</option>
            {Object.entries(TIPOS_INSIGHT).map(([k, v]) => (
              <option key={k} value={k}>
                {v}
              </option>
            ))}
          </select>
        </label>
        <label>
          <input type="checkbox" checked={verDescartados} onChange={(e) => setVerDescartados(e.target.checked)} /> Ver
          descartados
        </label>
      </div>
      {h.error ? (
        <ErrorState compacto onReintentar={h.recargar} />
      ) : !h.datos ? (
        <LoadingState texto="Cargando historial…" />
      ) : h.datos.length === 0 ? (
        <EmptyState compacto titulo="Aún no hay análisis guardados">Genera tu primer análisis con el botón de arriba.</EmptyState>
      ) : (
        <ul className="ia-historial">
          {h.datos.map((it) => (
            <li key={it.id} className={`ia-historial__item ${it.is_read ? '' : 'is-nuevo'} ${it.is_dismissed ? 'is-descartado' : ''}`}>
              <div className="ia-historial__cabecera">
                <strong>{it.title}</strong>
                <div className="ia-historial__insignias">
                  {!it.is_read && <Badge tono="marca">Nuevo</Badge>}
                  <Badge>{TIPOS_INSIGHT[it.insight_type] ?? it.insight_type}</Badge>
                  {it.insight_type !== 'summary' && it.insight_type !== 'featured_product' && (
                    <Badge tono={prioridad(it.priority).tono}>{prioridad(it.priority).texto}</Badge>
                  )}
                </div>
              </div>
              <p className="ia-texto">{it.description}</p>
              <small>
                {formatearFechaHora(it.generated_at)}
                {it.period_from && ` · periodo ${formatearFecha(it.period_from)} – ${formatearFecha(it.period_to)}`}
                {esAdmin && ` · ${it.scope === 'global' ? 'Toda la tienda' : (it.seller?.full_name ?? 'Vendedor')}`}
              </small>
              <div className="ia-historial__acciones">
                {!it.is_read && (
                  <Button variante="fantasma" tamano="sm" icono={Check} cargando={ocupado === it.id}
                    onClick={() => accion(marcarLeido, it, true)}>
                    Marcar como leído
                  </Button>
                )}
                {it.is_dismissed ? (
                  <Button variante="fantasma" tamano="sm" icono={RotateCcw} cargando={ocupado === it.id}
                    onClick={() => accion(descartar, it, false, 'Recuperado')}>
                    Recuperar
                  </Button>
                ) : (
                  <Button variante="fantasma" tamano="sm" icono={EyeOff} cargando={ocupado === it.id}
                    onClick={() => accion(descartar, it, true, 'Descartado')}>
                    Descartar
                  </Button>
                )}
              </div>
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}
