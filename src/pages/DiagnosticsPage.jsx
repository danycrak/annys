import { useEffect, useState } from 'react'
import { CheckCircle2, CircleSlash, Loader2, RefreshCw, XCircle } from 'lucide-react'
import Button from '@/components/ui/Button.jsx'
import { runConnectionDiagnostics } from '@/services/diagnosticsService.js'
import './DiagnosticsPage.css'

const ICONOS = { ok: CheckCircle2, error: XCircle, omitido: CircleSlash }

// Página técnica para comprobar la conexión React ↔ Supabase (fase 2).
export default function DiagnosticsPage() {
  const [resultados, setResultados] = useState(null)
  const [cargando, setCargando] = useState(true)
  const [ejecucion, setEjecucion] = useState(0)

  useEffect(() => {
    let activo = true
    runConnectionDiagnostics()
      .then((r) => activo && setResultados(r))
      .catch((e) => activo && setResultados([{ id: 'x', nombre: 'Error inesperado', estado: 'error', detalle: e.message }]))
      .finally(() => activo && setCargando(false))
    return () => {
      activo = false
    }
  }, [ejecucion])

  const repetir = () => {
    setCargando(true)
    setEjecucion((n) => n + 1)
  }

  const fallos = resultados?.filter((r) => r.estado === 'error').length ?? 0

  return (
    <section className="contenedor seccion diagnostico">
      <h1>Diagnóstico de conexión</h1>
      <p className="texto-tenue">
        Comprueba que la aplicación se conecta a Supabase y que la información privada está protegida
        para visitantes sin sesión.
      </p>

      {cargando ? (
        <p className="diagnostico__cargando">
          <Loader2 className="diagnostico__giro" size={18} aria-hidden="true" /> Comprobando…
        </p>
      ) : (
        <>
          <p className={`diagnostico__resumen ${fallos ? 'is-error' : 'is-ok'}`} role="status">
            {fallos ? `${fallos} comprobación(es) con problemas` : 'Todo correcto'}
          </p>
          <ul className="diagnostico__lista">
            {resultados.map((r) => {
              const Icono = ICONOS[r.estado]
              return (
                <li key={r.id} className={`diagnostico__item is-${r.estado}`}>
                  <Icono size={20} aria-hidden="true" />
                  <div>
                    <strong>{r.nombre}</strong>
                    <small>{r.detalle}</small>
                  </div>
                </li>
              )
            })}
          </ul>
        </>
      )}

      <Button variante="contorno" icono={RefreshCw} onClick={repetir} disabled={cargando}>
        Repetir
      </Button>
    </section>
  )
}
