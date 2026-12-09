import { Skeleton } from './States.jsx'
import './StatCard.css'

/**
 * Indicador numérico. Si "valor" es undefined se muestra un esqueleto de carga.
 * tono: 'normal' | 'exito' | 'aviso' | 'error' (colorea el valor).
 */
export default function StatCard({ icono: Icono, titulo, valor, nota, tono = 'normal' }) {
  const cargando = valor === undefined
  return (
    <article className="indicador" aria-busy={cargando}>
      <div className="indicador__cabecera">
        <span className="indicador__titulo">{titulo}</span>
        {Icono && (
          <span className="indicador__icono" aria-hidden="true">
            <Icono size={18} />
          </span>
        )}
      </div>
      {cargando ? (
        <Skeleton alto="1.75rem" ancho="60%" />
      ) : (
        <strong className={`indicador__valor cifra indicador__valor--${tono}`}>{valor}</strong>
      )}
      {nota && !cargando && <span className="indicador__nota">{nota}</span>}
    </article>
  )
}
