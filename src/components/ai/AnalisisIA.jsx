import { AlertTriangle, Lightbulb, Sparkles, Star } from 'lucide-react'
import Badge from '@/components/ui/Badge.jsx'
import { TIPOS_INSIGHT } from '@/services/aiService.js'
import { formatearFechaHora } from '@/utils/fechas.js'
import { formatearPrecio } from '@/utils/format.js'
import { prioridad } from './prioridad.js'

/** Resultado de un análisis: cifras de SQL al lado del texto de la IA. */
export default function AnalisisIA({ analisis }) {
  const c = analisis.cifras ?? {}
  const cifras = [
    ['Ventas netas', formatearPrecio(c.ventas_netas)],
    ['Ganancia bruta', formatearPrecio(c.utilidad_bruta)],
    ['Margen', c.margen_pct == null ? '—' : `${c.margen_pct} %`],
    ['Gastos', formatearPrecio(c.gastos)],
    ['Resultado', formatearPrecio(c.resultado)],
    ['Por cobrar', formatearPrecio(c.pendiente_total)],
  ]
  return (
    <div className="ia-analisis">
      <p className="ia-generado" data-prueba="generado">
        <Sparkles size={16} aria-hidden="true" /> Generado el {formatearFechaHora(analisis.generado_en)} (hora de Ecuador) · modelo{' '}
        {analisis.modelo}
        {analisis.guardado === false && ' · no se pudo guardar en el historial'}
      </p>

      {analisis.cifras_no_verificadas?.length > 0 && (
        <p className="ia-aviso" role="note" data-prueba="no-verificadas">
          <AlertTriangle size={16} aria-hidden="true" /> El texto menciona cifras que no están en los datos calculados (
          {analisis.cifras_no_verificadas.join(', ')}). Confía en las cifras de la tabla.
        </p>
      )}

      <div className="ia-resumen">
        <section className="bloque" aria-labelledby="ia-resumen-titulo">
          <div className="bloque__cabecera">
            <h2 id="ia-resumen-titulo">Resumen</h2>
          </div>
          <p className="ia-texto" data-prueba="resumen">
            {analisis.resumen}
          </p>
        </section>
        <section className="bloque" aria-labelledby="ia-cifras-titulo">
          <div className="bloque__cabecera">
            <h2 id="ia-cifras-titulo">Cifras del periodo</h2>
            <p>Calculadas por la base de datos, no por la IA</p>
          </div>
          <dl className="ia-cifras" data-prueba="cifras">
            {cifras.map(([t, v]) => (
              <div key={t}>
                <dt>{t}</dt>
                <dd>{v}</dd>
              </div>
            ))}
          </dl>
        </section>
      </div>

      <section className="bloque" aria-labelledby="ia-rec-titulo">
        <div className="bloque__cabecera">
          <h2 id="ia-rec-titulo">Recomendaciones</h2>
        </div>
        {analisis.recomendaciones?.length ? (
          <ul className="ia-tarjetas" data-prueba="recomendaciones">
            {analisis.recomendaciones.map((r, i) => (
              <li key={i} className="ia-tarjeta">
                <div className="ia-tarjeta__cabecera">
                  <Lightbulb size={18} aria-hidden="true" />
                  <strong>{r.titulo}</strong>
                </div>
                <p>{r.detalle}</p>
                <div className="ia-tarjeta__pie">
                  <Badge tono={prioridad(r.prioridad).tono}>{prioridad(r.prioridad).texto}</Badge>
                  <Badge>{TIPOS_INSIGHT[r.tipo] ?? 'Recomendación'}</Badge>
                  {r.cifra_referencia && <span className="ia-referencia">Dato: {r.cifra_referencia}</span>}
                </div>
              </li>
            ))}
          </ul>
        ) : (
          <p className="ia-vacio">La IA no propuso recomendaciones para este periodo.</p>
        )}
      </section>

      <section className="bloque" aria-labelledby="ia-dest-titulo">
        <div className="bloque__cabecera">
          <h2 id="ia-dest-titulo">Productos destacados</h2>
        </div>
        {analisis.productos_destacados?.length ? (
          <ul className="bloque-lista" data-prueba="destacados">
            {analisis.productos_destacados.map((d) => (
              <li key={d.producto_id} className="bloque-lista__fila">
                <span className="bloque-lista__icono">
                  <Star size={18} aria-hidden="true" />
                </span>
                <span className="bloque-lista__texto">
                  <strong>{d.nombre}</strong>
                  <span>{d.motivo}</span>
                </span>
              </li>
            ))}
          </ul>
        ) : (
          <p className="ia-vacio">Sin productos destacados en este periodo.</p>
        )}
      </section>
    </div>
  )
}
