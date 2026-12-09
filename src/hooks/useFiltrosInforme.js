import { useCallback, useMemo } from 'react'
import { useSearchParams } from 'react-router-dom'
import { PRESETS, hoyEc, resolverPeriodo } from '@/utils/periodos.js'
import { useAuth } from './useAuth.js'

/**
 * Filtros de los informes guardados en la URL (se pueden recargar y compartir):
 * ?periodo=hoy|7d|30d|mes|mesant|rango & desde & hasta & vendedor & categoria.
 * Un vendedor nunca usa el filtro de vendedor: la base de datos ya le limita a lo suyo.
 */
export function useFiltrosInforme() {
  const [params, setParams] = useSearchParams()
  const { role } = useAuth()
  const esAdmin = role === 'admin'

  const preset = PRESETS[params.get('periodo')] ? params.get('periodo') : 'mes'
  const desdeUrl = params.get('desde')
  const hastaUrl = params.get('hasta')
  const hoy = hoyEc()
  const periodo = useMemo(
    () => resolverPeriodo(preset, { desde: desdeUrl, hasta: hastaUrl }, hoy),
    [preset, desdeUrl, hastaUrl, hoy],
  )
  const vendedorId = esAdmin ? (params.get('vendedor') ?? '') : ''
  const categoriaId = params.get('categoria') ?? ''

  const cambiar = useCallback(
    (cambios) => {
      setParams(
        (actual) => {
          const nuevos = new URLSearchParams(actual)
          for (const [clave, valor] of Object.entries(cambios)) {
            if (valor) nuevos.set(clave, valor)
            else nuevos.delete(clave)
          }
          if (nuevos.get('periodo') !== 'rango') {
            nuevos.delete('desde')
            nuevos.delete('hasta')
          }
          if (nuevos.get('periodo') === 'mes') nuevos.delete('periodo')
          return nuevos
        },
        { replace: true },
      )
    },
    [setParams],
  )

  return { esAdmin, preset, periodo, vendedorId, categoriaId, hoy, params, cambiar }
}
