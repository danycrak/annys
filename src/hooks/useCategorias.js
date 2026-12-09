import { useContext } from 'react'
import { CategoriasContext } from '@/context/categoriasContextInstance.js'

/** { activas, error, recargar }. activas es undefined mientras carga. Usar dentro de <CategoriasProvider>. */
export function useCategorias() {
  const ctx = useContext(CategoriasContext)
  if (!ctx) throw new Error('useCategorias debe usarse dentro de <CategoriasProvider>.')
  return ctx
}
