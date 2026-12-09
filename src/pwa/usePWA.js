import { useSyncExternalStore } from 'react'
import { leerEstado, suscribir } from './pwa.js'

/** Estado de la PWA: { hayVersionNueva, puedeInstalar, instalada, enLinea }. */
export function usePWA() {
  return useSyncExternalStore(suscribir, leerEstado)
}
