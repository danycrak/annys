import { formatearPrecio } from '@/utils/format.js'
import './Graficos.css'

/**
 * Barras horizontales (ranking) con HTML/CSS: cada fila muestra etiqueta, barra y valor,
 * así que el gráfico ya es legible sin ver la barra (accesible e imprimible).
 * filas: [{ id, etiqueta, valor, nota? }]
 */
export default function HBarChart({ titulo, filas, formato = formatearPrecio, color = 'var(--color-rosa-profundo)', vacio = 'Sin datos en este periodo.' }) {
  const max = Math.max(0, ...filas.map((f) => Math.abs(f.valor)))
  return (
    <figure className="grafico">
      {titulo && <figcaption className="grafico__titulo">{titulo}</figcaption>}
      {!filas.length || max === 0 ? (
        <p className="grafico__vacio">{vacio}</p>
      ) : (
        <ul className="barras-h">
          {filas.map((f) => (
            <li key={f.id ?? f.etiqueta} className="barras-h__fila">
              <span className="barras-h__etiqueta">
                {f.etiqueta}
                {f.nota && <small className="texto-tenue"> · {f.nota}</small>}
              </span>
              <span className="barras-h__pista" aria-hidden="true">
                <span
                  className="barras-h__barra"
                  style={{
                    width: `${(Math.abs(f.valor) / max) * 100}%`,
                    background: f.valor < 0 ? 'var(--color-error)' : color,
                  }}
                />
              </span>
              <span className={`barras-h__valor cifra ${f.valor < 0 ? 'texto-error' : ''}`}>{formato(f.valor)}</span>
            </li>
          ))}
        </ul>
      )}
    </figure>
  )
}
