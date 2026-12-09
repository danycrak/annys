import { useCallback } from 'react'
import { useSearchParams } from 'react-router-dom'
import { aTextoMes, deTextoMes, mesActual } from '@/utils/fechas.js'
import { useAuth } from './useAuth.js'

/**
 * Filtros del panel guardados en la URL (se pueden recargar y compartir):
 * ?mes=AAAA-MM & vendedor=<id> & otros. Un vendedor nunca usa el filtro de vendedor:
 * RLS ya le limita a lo suyo.
 */
export function useFiltrosPanel() {
  const [params, setParams] = useSearchParams()
  const { role } = useAuth()
  const esAdmin = role === 'admin'

  const periodo = deTextoMes(params.get('mes')) ?? mesActual()
  const vendedorId = esAdmin ? (params.get('vendedor') ?? '') : ''

  const cambiar = useCallback(
    (cambios) => {
      setParams(
        (actual) => {
          const nuevos = new URLSearchParams(actual)
          for (const [clave, valor] of Object.entries(cambios)) {
            if (valor) nuevos.set(clave, valor)
            else nuevos.delete(clave)
          }
          return nuevos
        },
        { replace: true },
      )
    },
    [setParams],
  )

  return {
    esAdmin,
    periodo,
    vendedorId,
    params,
    cambiar,
    cambiarPeriodo: (p) => cambiar({ mes: aTextoMes(p) === aTextoMes(mesActual()) ? '' : aTextoMes(p) }),
  }
}
