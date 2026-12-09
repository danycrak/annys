import './DataTable.css'

/**
 * Tabla de datos que en celulares se convierte en tarjetas apiladas.
 * columnas: [{ clave, titulo, render?(fila), alinear?: 'derecha', principal?: true, ocultarEnMovil?: true }]
 * La columna "principal" se muestra como título de la tarjeta en móvil.
 */
export default function DataTable({ columnas, filas, claveFila = (f) => f.id, titulo, vacio }) {
  if (!filas?.length) return vacio ?? null

  return (
    <div className="tabla-datos">
      <table>
        {titulo && <caption className="solo-lectores">{titulo}</caption>}
        <thead>
          <tr>
            {columnas.map((c) => (
              <th key={c.clave} scope="col" className={c.alinear === 'derecha' ? 'is-derecha' : undefined}>
                {c.titulo}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {filas.map((fila) => (
            <tr key={claveFila(fila)}>
              {columnas.map((c) => (
                <td
                  key={c.clave}
                  data-etiqueta={c.titulo}
                  className={[
                    c.alinear === 'derecha' && 'is-derecha cifra',
                    c.principal && 'is-principal',
                    c.ocultarEnMovil && 'is-oculta-movil',
                  ]
                    .filter(Boolean)
                    .join(' ') || undefined}
                >
                  {c.render ? c.render(fila) : fila[c.clave]}
                </td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}
