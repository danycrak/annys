import { createElement } from 'react'
import { Link } from 'react-router-dom'
import { iconoCategoria } from './iconoCategoria.js'
import { rutaCatalogo } from '@/routes/paths.js'
import './CategoryCard.css'

/** Acceso a una categoría del catálogo. */
export default function CategoryCard({ categoria }) {
  return (
    <Link to={rutaCatalogo({ categoria: categoria.id })} className="tarjeta-categoria">
      <span className="tarjeta-categoria__icono" aria-hidden="true">
        {createElement(iconoCategoria(categoria), { size: 26 })}
      </span>
      <span className="tarjeta-categoria__nombre">{categoria.name}</span>
      {categoria.description && <span className="tarjeta-categoria__detalle">{categoria.description}</span>}
    </Link>
  )
}
