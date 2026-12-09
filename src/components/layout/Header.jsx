import { useEffect, useState } from 'react'
import { NavLink, useLocation, useNavigate } from 'react-router-dom'
import { LayoutDashboard, LogIn, Menu, Search, X } from 'lucide-react'
import Logo from '@/components/layout/Logo.jsx'
import MenuCategorias from '@/components/layout/MenuCategorias.jsx'
import SearchBar from '@/components/ui/SearchBar.jsx'
import { BRAND } from '@/config/brand.js'
import { useAuth } from '@/hooks/useAuth.js'
import { PATHS, panelPorRol, rutaCatalogo } from '@/routes/paths.js'
import './Header.css'

export default function Header() {
  const [menuAbierto, setMenuAbierto] = useState(false)
  const [buscadorAbierto, setBuscadorAbierto] = useState(false)
  const { status, role } = useAuth()
  const conectado = status === 'activo'
  const navigate = useNavigate()
  const { pathname, search } = useLocation()
  const qActual = pathname === PATHS.catalogo ? new URLSearchParams(search).get('q') ?? '' : ''

  // Al navegar se cierran el menú y el buscador móvil (ajuste durante el render, sin efecto).
  const ubicacion = pathname + search
  const [ubicacionPrevia, setUbicacionPrevia] = useState(ubicacion)
  if (ubicacion !== ubicacionPrevia) {
    setUbicacionPrevia(ubicacion)
    setMenuAbierto(false)
    setBuscadorAbierto(false)
  }

  // Esc cierra el menú móvil.
  useEffect(() => {
    if (!menuAbierto) return
    const alPulsar = (e) => e.key === 'Escape' && setMenuAbierto(false)
    window.addEventListener('keydown', alPulsar)
    return () => window.removeEventListener('keydown', alPulsar)
  }, [menuAbierto])

  const buscar = (q) => {
    const params = new URLSearchParams(pathname === PATHS.catalogo ? search : '')
    if (q) params.set('q', q)
    else params.delete('q')
    navigate(pathname === PATHS.catalogo ? `${PATHS.catalogo}?${params}` : rutaCatalogo({ q }))
  }

  return (
    <header className="header">
      <div className="contenedor header__barra">
        <div className="header__marca">
          <Logo tamano={52} />
          <span className="header__eslogan">{BRAND.eslogan}</span>
        </div>

        <SearchBar
          key={`escritorio-${qActual}`}
          valorInicial={qActual}
          onBuscar={buscar}
          tamano="sm"
          className="header__buscador"
        />

        <div className="header__acciones-movil">
          <button
            type="button"
            className="header__icono"
            aria-expanded={buscadorAbierto}
            aria-controls="buscador-movil"
            aria-label={buscadorAbierto ? 'Cerrar buscador' : 'Buscar productos'}
            onClick={() => {
              setBuscadorAbierto((v) => !v)
              setMenuAbierto(false)
            }}
          >
            {buscadorAbierto ? <X size={22} /> : <Search size={22} />}
          </button>
          <button
            type="button"
            className="header__icono"
            aria-expanded={menuAbierto}
            aria-controls="menu-principal"
            aria-label={menuAbierto ? 'Cerrar menú' : 'Abrir menú'}
            onClick={() => {
              setMenuAbierto((v) => !v)
              setBuscadorAbierto(false)
            }}
          >
            {menuAbierto ? <X size={24} /> : <Menu size={24} />}
          </button>
        </div>

        <nav id="menu-principal" className={`header__nav ${menuAbierto ? 'is-abierto' : ''}`} aria-label="Principal">
          <NavLink to={PATHS.inicio} end className="header__enlace">
            Inicio
          </NavLink>
          <MenuCategorias key={ubicacion} />
          <NavLink to={PATHS.catalogo} className="header__enlace">
            Catálogo
          </NavLink>
          {status !== 'cargando' && (
            <NavLink
              to={conectado ? panelPorRol(role) : PATHS.login}
              className="header__enlace header__enlace--acceso"
            >
              {conectado ? <LayoutDashboard size={16} aria-hidden="true" /> : <LogIn size={16} aria-hidden="true" />}
              {conectado ? 'Mi panel' : 'Ingresar'}
            </NavLink>
          )}
        </nav>
      </div>

      {buscadorAbierto && (
        <div id="buscador-movil" className="header__buscador-movil contenedor">
          <SearchBar key={`movil-${qActual}`} valorInicial={qActual} onBuscar={buscar} />
        </div>
      )}
    </header>
  )
}
