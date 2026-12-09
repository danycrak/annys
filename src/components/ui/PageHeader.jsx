import './PageHeader.css'

/** Encabezado de página del panel: título, descripción y acciones. */
export default function PageHeader({ titulo, descripcion, acciones, children }) {
  return (
    <header className="encabezado-pagina">
      <div className="encabezado-pagina__textos">
        <h1>{titulo}</h1>
        {descripcion && <p className="texto-tenue">{descripcion}</p>}
      </div>
      {acciones && <div className="encabezado-pagina__acciones">{acciones}</div>}
      {children}
    </header>
  )
}
