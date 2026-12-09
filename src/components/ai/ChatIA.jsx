import { useId, useRef, useState } from 'react'
import { AlertTriangle, Bot, Send, UserRound } from 'lucide-react'
import Button from '@/components/ui/Button.jsx'
import { preguntar } from '@/services/aiService.js'
import { formatearFechaHora } from '@/utils/fechas.js'

const EJEMPLOS = ['¿Qué producto me deja más margen?', '¿Cómo van mis ventas frente al periodo anterior?', '¿En qué gasto más?']
const MAX = 1000

/**
 * Chat con ANNYS AI. La conversación NO se guarda: vive en esta pantalla y se pierde al salir.
 * Se envían como contexto solo los 6 últimos mensajes.
 */
export default function ChatIA({ desde, hasta, vendedorId, onUsado, deshabilitado }) {
  const id = useId()
  const [mensajes, setMensajes] = useState([])
  const [texto, setTexto] = useState('')
  const [enviando, setEnviando] = useState(false)
  const [error, setError] = useState('')
  const lista = useRef(null)

  const enviar = async (pregunta) => {
    const limpio = pregunta.trim()
    if (limpio.length < 2 || enviando) return
    setError('')
    setEnviando(true)
    const historial = mensajes.map((m) => ({ rol: m.rol, texto: m.texto }))
    setMensajes((m) => [...m, { rol: 'usuario', texto: limpio }])
    setTexto('')
    try {
      const r = await preguntar({ desde, hasta, vendedorId, mensaje: limpio, historial })
      setMensajes((m) => [
        ...m,
        { rol: 'asistente', texto: r.respuesta, generado: r.generado_en, noVerificadas: r.cifras_no_verificadas ?? [] },
      ])
    } catch (e) {
      setError(e.message)
      setMensajes((m) => m.slice(0, -1))
      setTexto(limpio)
    } finally {
      setEnviando(false)
      onUsado?.()
      requestAnimationFrame(() => lista.current?.lastElementChild?.scrollIntoView({ block: 'nearest' }))
    }
  }

  return (
    <section className="bloque ia-chat" aria-labelledby={`${id}-t`} data-prueba="chat">
      <div className="bloque__cabecera">
        <h2 id={`${id}-t`}>Pregúntale a ANNYS AI</h2>
        <p>La conversación no se guarda. Usa las cifras del periodo elegido.</p>
      </div>
      {mensajes.length === 0 ? (
        <div className="ia-chat__ejemplos">
          {EJEMPLOS.map((e) => (
            <button key={e} type="button" className="ia-chip" onClick={() => enviar(e)} disabled={enviando || deshabilitado}>
              {e}
            </button>
          ))}
        </div>
      ) : (
        <ol className="ia-chat__lista" ref={lista} aria-live="polite">
          {mensajes.map((m, i) => (
            <li key={i} className={`ia-msg ia-msg--${m.rol}`}>
              <span className="ia-msg__icono" aria-hidden="true">
                {m.rol === 'usuario' ? <UserRound size={16} /> : <Bot size={16} />}
              </span>
              <div>
                <p className="ia-texto">{m.texto}</p>
                {m.generado && <small>Generado el {formatearFechaHora(m.generado)}</small>}
                {m.noVerificadas?.length > 0 && (
                  <small className="ia-msg__aviso">
                    <AlertTriangle size={14} aria-hidden="true" /> Cifras que no están en los datos: {m.noVerificadas.join(', ')}
                  </small>
                )}
              </div>
            </li>
          ))}
          {enviando && <li className="ia-msg ia-msg--asistente ia-msg--pensando">ANNYS AI está pensando…</li>}
        </ol>
      )}
      {error && (
        <p className="ia-error" role="alert">
          {error}
        </p>
      )}
      <form
        className="ia-chat__form"
        onSubmit={(e) => {
          e.preventDefault()
          enviar(texto)
        }}
      >
        <label htmlFor={`${id}-m`} className="solo-lectores">
          Tu pregunta
        </label>
        <textarea
          id={`${id}-m`}
          rows={2}
          maxLength={MAX}
          value={texto}
          placeholder="Escribe tu pregunta sobre ventas, productos o gastos…"
          onChange={(e) => setTexto(e.target.value)}
          onKeyDown={(e) => {
            if (e.key === 'Enter' && !e.shiftKey) {
              e.preventDefault()
              enviar(texto)
            }
          }}
          disabled={deshabilitado}
        />
        <div className="ia-chat__acciones">
          <small>
            {texto.length}/{MAX}
          </small>
          <Button type="submit" tamano="sm" icono={Send} cargando={enviando} disabled={deshabilitado || texto.trim().length < 2}>
            Enviar
          </Button>
        </div>
      </form>
    </section>
  )
}
