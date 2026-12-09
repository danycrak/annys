import { useCallback, useEffect, useState } from 'react'

/**
 * Carga datos asíncronos con estados de carga y error, y permite reintentar.
 * Cada combinación de `deps` es una consulta distinta: mientras llega su respuesta,
 * `datos` es undefined (la interfaz muestra el estado de carga, no datos viejos).
 * Con { conservar: true }, al recargar la MISMA consulta (recargar()) se siguen mostrando los datos
 * anteriores hasta que llegan los nuevos (útil en formularios para no desmontar la pantalla).
 */
export function useDatos(cargar, deps, { conservar = false } = {}) {
  const [intento, setIntento] = useState(0)
  const base = JSON.stringify(deps)
  const clave = JSON.stringify([...deps, intento])
  const [estado, setEstado] = useState({ clave: null, base: null, datos: undefined, error: null })

  useEffect(() => {
    let vigente = true
    Promise.resolve()
      .then(cargar)
      .then((datos) => vigente && setEstado({ clave, base, datos, error: null }))
      .catch((error) => {
        if (!vigente) return
        console.error(error)
        setEstado({ clave, base, datos: undefined, error })
      })
    return () => {
      vigente = false
    }
    // `cargar` cambia junto con `deps`; la clave las resume.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [clave])

  const recargar = useCallback(() => setIntento((n) => n + 1), [])
  const actual = estado.clave === clave
  const previos = conservar && estado.base === base && !estado.error
  return {
    datos: actual || previos ? estado.datos : undefined,
    error: actual ? estado.error : null,
    cargando: !actual,
    recargar,
  }
}
