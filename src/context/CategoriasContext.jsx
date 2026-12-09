import { useMemo } from 'react'
import { useDatos } from '@/hooks/useDatos.js'
import { listActiveCategories } from '@/services/categoriesService.js'
import { CategoriasContext } from './categoriasContextInstance.js'

/**
 * Categorías ACTIVAS compartidas por la tienda (menú, portada y filtros del catálogo).
 * Se cargan una vez; cuando el admin crea, edita, activa o desactiva una, la página de
 * gestión llama a recargar() y toda la tienda se actualiza sin recargar el navegador.
 */
export function CategoriasProvider({ children }) {
  const { datos, error, recargar } = useDatos(listActiveCategories, [])
  const valor = useMemo(() => ({ activas: datos, error, recargar }), [datos, error, recargar])
  return <CategoriasContext.Provider value={valor}>{children}</CategoriasContext.Provider>
}
