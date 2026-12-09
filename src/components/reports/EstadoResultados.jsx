import { formatearPrecio } from '@/utils/format.js'
import '@/pages/panel/ReportsPage.css'

/** Estado de resultados (mismas cifras que el cierre mensual). r: resumen de report_summary. */
export default function EstadoResultados({ r }) {
  const filas = [
    { texto: 'Ventas brutas (con descuentos)', valor: r.gross_sales },
    { texto: '(−) Devoluciones', valor: -r.returns },
    { texto: 'Ventas netas', valor: r.net_sales, total: true },
    { texto: '(−) Costo de ventas (costo histórico)', valor: -r.cost_of_sales },
    { texto: 'Ganancia bruta', valor: r.gross_profit, total: true },
    { texto: '(−) Gastos operativos', valor: -r.expenses },
    { texto: 'Resultado del periodo', valor: r.result, total: true, final: true },
  ]
  return (
    <table className="resultados">
      <caption className="solo-lectores">Estado de resultados</caption>
      <tbody>
        {filas.map((f) => (
          <tr key={f.texto} className={[f.total && 'is-total', f.final && 'is-final'].filter(Boolean).join(' ') || undefined}>
            <th scope="row">{f.texto}</th>
            <td className={`cifra ${f.final && f.valor < 0 ? 'texto-error' : ''}`}>{formatearPrecio(f.valor)}</td>
          </tr>
        ))}
      </tbody>
    </table>
  )
}
