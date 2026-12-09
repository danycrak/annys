import { useSyncExternalStore } from 'react'

// Devuelve true si la media query coincide. Ej.: useMediaQuery('(min-width: 768px)')
export function useMediaQuery(query) {
  return useSyncExternalStore(
    (aviso) => {
      const mql = window.matchMedia(query)
      mql.addEventListener('change', aviso)
      return () => mql.removeEventListener('change', aviso)
    },
    () => window.matchMedia(query).matches,
    () => false,
  )
}
