import { Link } from 'react-router-dom'
import { PackageX, Timer } from 'lucide-react'
import { rutaEditarProducto } from '@/routes/paths.js'

/** Alertas calculadas por SQL (no por la IA). Se muestran aunque la IA falle. */
export default function AlertasInventario({ alertas, mostrarVendedor }) {
  const { bajoMinimo, sinVenta } = alertas
  const fila = (p, icono, dato, aviso) => (
    <li key={p.product_id} className="bloque-lista__fila">
      <span className={`bloque-lista__icono ${aviso ? 'bloque-lista__icono--aviso' : ''}`}>{icono}</span>
      <span className="bloque-lista__texto">
        <strong>
          <Link to={rutaEditarProducto(p.product_id)}>{p.product_name}</Link>
        </strong>
        <span>{mostrarVendedor ? `${p.seller_name} · ${dato}` : dato}</span>
      </span>
    </li>
  )
  return (
    <section className="bloque" aria-labelledby="ia-alertas-titulo" data-prueba="alertas">
      <div className="bloque__cabecera">
        <h2 id="ia-alertas-titulo">Alertas de inventario</h2>
        <p>Calculadas por la base de datos: no gastan consultas de IA</p>
      </div>
      {bajoMinimo.length === 0 && sinVenta.length === 0 ? (
        <p className="ia-vacio">Todo en orden: ningún producto activo bajo el mínimo ni sin ventas en 60 días.</p>
      ) : (
        <ul className="bloque-lista">
          {bajoMinimo.slice(0, 10).map((p) =>
            fila(p, <PackageX size={18} aria-hidden="true" />, `Stock ${p.stock} (mínimo ${p.minimum_stock})`, true),
          )}
          {sinVenta.slice(0, 10).map((p) =>
            fila(p, <Timer size={18} aria-hidden="true" />, `${p.days_without_sale} días sin vender · stock ${p.stock}`, false),
          )}
        </ul>
      )}
    </section>
  )
}
