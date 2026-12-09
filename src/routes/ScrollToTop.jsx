import { useEffect } from 'react'
import { useLocation } from 'react-router-dom'

/** Al cambiar de página (no de filtros), vuelve al inicio de la pantalla. */
export default function ScrollToTop() {
  const { pathname } = useLocation()
  useEffect(() => {
    window.scrollTo(0, 0)
  }, [pathname])
  return null
}
