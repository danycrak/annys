import { useId } from 'react'
import SelectFilter from '@/components/panel/SelectFilter.jsx'
import { MAX_DIAS, PRESETS, diasEntre, sumarDias } from '@/utils/periodos.js'
import '@/components/panel/PanelFiltros.css'

/** Selector de periodo: Hoy, 7 días, 30 días, mes actual, mes anterior o rango (días de Ecuador). */
export default function PeriodFilter({ preset, periodo, hoy, onCambiar }) {
  const idDesde = useId()
  const idHasta = useId()
  // Al mover un extremo, se ajusta el otro para que el rango sea válido (máximo 366 días).
  const cambiarDesde = (desde) => {
    let hasta = periodo.hasta < desde ? desde : periodo.hasta
    if (diasEntre(desde, hasta) > MAX_DIAS) hasta = sumarDias(desde, MAX_DIAS)
    if (hasta > hoy) hasta = hoy
    onCambiar({ periodo: 'rango', desde, hasta })
  }
  const cambiarHasta = (hasta) => {
    let desde = periodo.desde > hasta ? hasta : periodo.desde
    if (diasEntre(desde, hasta) > MAX_DIAS) desde = sumarDias(hasta, -MAX_DIAS)
    onCambiar({ periodo: 'rango', desde, hasta })
  }
  return (
    <>
      <SelectFilter
        etiqueta="Periodo"
        valor={preset}
        opciones={Object.entries(PRESETS).map(([valor, texto]) => ({ valor, texto }))}
        onCambiar={(p) =>
          onCambiar(p === 'rango' ? { periodo: p, desde: periodo.desde, hasta: periodo.hasta } : { periodo: p })
        }
      />
      {preset === 'rango' && (
        <>
          <div className="filtro">
            <label htmlFor={idDesde} className="filtro__etiqueta">
              Desde
            </label>
            <input
              id={idDesde}
              type="date"
              className="filtro__control"
              value={periodo.desde}
              max={hoy}
              onChange={(e) => e.target.value && cambiarDesde(e.target.value)}
            />
          </div>
          <div className="filtro">
            <label htmlFor={idHasta} className="filtro__etiqueta">
              Hasta
            </label>
            <input
              id={idHasta}
              type="date"
              className="filtro__control"
              value={periodo.hasta}
              max={hoy}
              onChange={(e) => e.target.value && cambiarHasta(e.target.value)}
            />
          </div>
        </>
      )}
    </>
  )
}
