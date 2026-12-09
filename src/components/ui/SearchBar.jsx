import { useId, useState } from 'react'
import { Search, X } from 'lucide-react'
import './SearchBar.css'

/**
 * Buscador accesible. Llama a onBuscar(texto) al enviar.
 * Si se pasa "valor" funciona controlado desde fuera (p. ej. la URL del catálogo).
 */
export default function SearchBar({
  valorInicial = '',
  onBuscar,
  placeholder = 'Buscar productos',
  etiqueta = 'Buscar productos',
  tamano = 'md',
  className = '',
}) {
  const id = useId()
  const [texto, setTexto] = useState(valorInicial)

  const enviar = (e) => {
    e.preventDefault()
    onBuscar(texto.trim())
  }

  const limpiar = () => {
    setTexto('')
    onBuscar('')
  }

  return (
    <form role="search" className={`buscador buscador--${tamano} ${className}`.trim()} onSubmit={enviar}>
      <label htmlFor={id} className="solo-lectores">
        {etiqueta}
      </label>
      <Search size={18} className="buscador__lupa" aria-hidden="true" />
      <input
        id={id}
        type="search"
        className="buscador__campo"
        placeholder={placeholder}
        value={texto}
        onChange={(e) => setTexto(e.target.value)}
        enterKeyHint="search"
        autoComplete="off"
        maxLength={80}
      />
      {texto && (
        <button type="button" className="buscador__limpiar" onClick={limpiar} aria-label="Borrar búsqueda">
          <X size={16} aria-hidden="true" />
        </button>
      )}
      <button type="submit" className="buscador__enviar">
        Buscar
      </button>
    </form>
  )
}
