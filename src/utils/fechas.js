/**
 * Fechas en la zona horaria del negocio (Ecuador, UTC-05:00, sin horario de verano).
 * Los periodos se expresan como instantes con zona -05:00 para las columnas timestamptz
 * y como 'AAAA-MM-DD' para las columnas date.
 */
export const ZONA = 'America/Guayaquil'

const dos = (n) => String(n).padStart(2, '0')

/** { anio, mes } de hoy en Ecuador (mes de 1 a 12). */
export function mesActual() {
  const partes = new Intl.DateTimeFormat('en-CA', { timeZone: ZONA, year: 'numeric', month: '2-digit' }).formatToParts(
    new Date(),
  )
  return {
    anio: Number(partes.find((p) => p.type === 'year').value),
    mes: Number(partes.find((p) => p.type === 'month').value),
  }
}

/** Límites del mes: desde (incluido) y hasta (excluido). */
export function periodoMes(anio, mes) {
  const sigAnio = mes === 12 ? anio + 1 : anio
  const sigMes = mes === 12 ? 1 : mes + 1
  const desdeFecha = `${anio}-${dos(mes)}-01`
  const hastaFecha = `${sigAnio}-${dos(sigMes)}-01`
  return {
    desdeFecha,
    hastaFecha,
    desdeInstante: `${desdeFecha}T00:00:00-05:00`,
    hastaInstante: `${hastaFecha}T00:00:00-05:00`,
  }
}

/** Mes anterior a { anio, mes }. */
export function mesAnterior({ anio, mes }) {
  return mes === 1 ? { anio: anio - 1, mes: 12 } : { anio, mes: mes - 1 }
}

/** 'AAAA-MM' <-> { anio, mes } (para inputs type="month" y la URL). */
export const aTextoMes = ({ anio, mes }) => `${anio}-${dos(mes)}`
export function deTextoMes(texto) {
  const m = /^(\d{4})-(\d{2})$/.exec(texto ?? '')
  if (!m) return null
  const mes = Number(m[2])
  return mes >= 1 && mes <= 12 ? { anio: Number(m[1]), mes } : null
}

const nombreMes = new Intl.DateTimeFormat('es-EC', { month: 'long', year: 'numeric', timeZone: 'UTC' })
/** "diciembre de 2026" */
export function formatearMes({ anio, mes }) {
  return nombreMes.format(new Date(Date.UTC(anio, mes - 1, 15)))
}

const fechaCorta = new Intl.DateTimeFormat('es-EC', { day: '2-digit', month: 'short', year: 'numeric', timeZone: ZONA })
const fechaHora = new Intl.DateTimeFormat('es-EC', {
  day: '2-digit',
  month: 'short',
  hour: '2-digit',
  minute: '2-digit',
  timeZone: ZONA,
})

/** Fecha de una columna timestamptz o date. Las 'AAAA-MM-DD' se muestran tal cual (sin desfase). */
export function formatearFecha(valor) {
  if (!valor) return '—'
  if (/^\d{4}-\d{2}-\d{2}$/.test(valor)) {
    const [a, m, d] = valor.split('-').map(Number)
    return new Intl.DateTimeFormat('es-EC', { day: '2-digit', month: 'short', year: 'numeric', timeZone: 'UTC' }).format(
      new Date(Date.UTC(a, m - 1, d)),
    )
  }
  return fechaCorta.format(new Date(valor))
}

export function formatearFechaHora(valor) {
  return valor ? fechaHora.format(new Date(valor)) : '—'
}
