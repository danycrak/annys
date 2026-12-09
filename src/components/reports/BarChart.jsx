import { useId } from 'react'
import { formatearPrecio } from '@/utils/format.js'
import './Graficos.css'

/**
 * Gráfico de barras agrupadas en SVG propio (sin librerías).
 * datos: [{ etiqueta, [clave]: número }]   series: [{ clave, nombre, color }]
 * Incluye leyenda, títulos emergentes y una tabla con los mismos datos para lectores de pantalla.
 */
export default function BarChart({ titulo, datos, series, formato = formatearPrecio, vacio = 'Sin datos en este periodo.' }) {
  const id = useId()
  const hayDatos = datos.some((d) => series.some((s) => d[s.clave] !== 0))
  if (!datos.length || !hayDatos) {
    return <p className="grafico__vacio">{vacio}</p>
  }

  const ancho = 640
  const alto = 220
  const m = { arriba: 12, abajo: 28, izq: 8, der: 8 }
  const valores = datos.flatMap((d) => series.map((s) => d[s.clave]))
  const max = Math.max(0, ...valores)
  const min = Math.min(0, ...valores)
  const rango = max - min || 1
  const y = (v) => m.arriba + ((max - v) / rango) * (alto - m.arriba - m.abajo)
  const anchoGrupo = (ancho - m.izq - m.der) / datos.length
  const anchoBarra = Math.max(2, Math.min(28, (anchoGrupo * 0.8) / series.length))
  const cadaEtiqueta = Math.ceil(datos.length / 10)

  return (
    <figure className="grafico" aria-labelledby={`${id}-t`}>
      <figcaption id={`${id}-t`} className="grafico__titulo">
        {titulo}
      </figcaption>
      <ul className="grafico__leyenda" aria-hidden="true">
        {series.map((s) => (
          <li key={s.clave}>
            <span style={{ background: s.color }} /> {s.nombre}
          </li>
        ))}
      </ul>
      <svg viewBox={`0 0 ${ancho} ${alto}`} className="grafico__svg" role="img" aria-label={titulo}>
        <line x1={m.izq} x2={ancho - m.der} y1={y(0)} y2={y(0)} className="grafico__eje" />
        {datos.map((d, i) => {
          const x0 = m.izq + i * anchoGrupo + (anchoGrupo - anchoBarra * series.length) / 2
          return (
            <g key={d.etiqueta + i}>
              {series.map((s, j) => {
                const v = d[s.clave]
                const yv = y(v)
                return (
                  <rect
                    key={s.clave}
                    x={x0 + j * anchoBarra}
                    y={Math.min(yv, y(0))}
                    width={anchoBarra - 1}
                    height={Math.max(v === 0 ? 0 : 1, Math.abs(y(0) - yv))}
                    fill={s.color}
                    rx="2"
                  >
                    <title>{`${d.etiqueta} · ${s.nombre}: ${formato(v)}`}</title>
                  </rect>
                )
              })}
              {i % cadaEtiqueta === 0 && (
                <text x={m.izq + i * anchoGrupo + anchoGrupo / 2} y={alto - 8} className="grafico__etiqueta" textAnchor="middle">
                  {d.etiqueta}
                </text>
              )}
            </g>
          )
        })}
      </svg>
      <details className="grafico__datos no-imprimir">
        <summary>Ver los datos del gráfico</summary>
        <div className="grafico__tabla">
          <table>
            <thead>
              <tr>
                <th scope="col">Fecha</th>
                {series.map((s) => (
                  <th key={s.clave} scope="col" className="is-derecha">
                    {s.nombre}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {datos.map((d, i) => (
                <tr key={d.etiqueta + i}>
                  <th scope="row">{d.etiqueta}</th>
                  {series.map((s) => (
                    <td key={s.clave} className="is-derecha cifra">
                      {formato(d[s.clave])}
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </details>
    </figure>
  )
}
