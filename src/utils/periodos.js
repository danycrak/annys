/**
 * Periodos de los informes, siempre en días completos de Ecuador (America/Guayaquil).
 * Un periodo es { desde: 'AAAA-MM-DD', hasta: 'AAAA-MM-DD' } con ambos días incluidos.
 * La base de datos convierte esos días en [desde 00:00, hasta+1 00:00) hora de Ecuador.
 */
import { ZONA } from './fechas.js'

const dos = (n) => String(n).padStart(2, '0')

/** Hoy en Ecuador como 'AAAA-MM-DD'. */
export function hoyEc() {
  return new Intl.DateTimeFormat('en-CA', { timeZone: ZONA }).format(new Date())
}

/** Suma días a una fecha 'AAAA-MM-DD' (sin zonas horarias de por medio). */
export function sumarDias(fecha, dias) {
  const [a, m, d] = fecha.split('-').map(Number)
  const f = new Date(Date.UTC(a, m - 1, d + dias))
  return `${f.getUTCFullYear()}-${dos(f.getUTCMonth() + 1)}-${dos(f.getUTCDate())}`
}

/** Días entre dos fechas (hasta − desde). */
export function diasEntre(desde, hasta) {
  const a = Date.parse(`${desde}T00:00:00Z`)
  const b = Date.parse(`${hasta}T00:00:00Z`)
  return Math.round((b - a) / 86400000)
}

export function finDeMes(anio, mes) {
  return `${anio}-${dos(mes)}-${dos(new Date(Date.UTC(anio, mes, 0)).getUTCDate())}`
}

export const PRESETS = {
  hoy: 'Hoy',
  '7d': 'Últimos 7 días',
  '30d': 'Últimos 30 días',
  mes: 'Mes actual',
  mesant: 'Mes anterior',
  rango: 'Rango personalizado',
}

export const MAX_DIAS = 366

/** Calcula { desde, hasta } a partir de un preset (o del rango indicado). */
export function resolverPeriodo(preset, { desde, hasta } = {}, hoy = hoyEc()) {
  const [a, m] = hoy.split('-').map(Number)
  switch (preset) {
    case 'hoy':
      return { desde: hoy, hasta: hoy }
    case '7d':
      return { desde: sumarDias(hoy, -6), hasta: hoy }
    case '30d':
      return { desde: sumarDias(hoy, -29), hasta: hoy }
    case 'mesant': {
      const pa = m === 1 ? a - 1 : a
      const pm = m === 1 ? 12 : m - 1
      return { desde: `${pa}-${dos(pm)}-01`, hasta: finDeMes(pa, pm) }
    }
    case 'rango': {
      const valido = (f) => /^\d{4}-\d{2}-\d{2}$/.test(f ?? '')
      let d = valido(desde) ? desde : `${a}-${dos(m)}-01`
      let h = valido(hasta) ? hasta : hoy
      if (h > hoy) h = hoy
      if (d > h) d = h
      if (diasEntre(d, h) > MAX_DIAS) d = sumarDias(h, -MAX_DIAS)
      return { desde: d, hasta: h }
    }
    case 'mes':
    default:
      return { desde: `${a}-${dos(m)}-01`, hasta: hoy }
  }
}

/** Agrupación de los gráficos: por día hasta 62 días; por mes si el periodo es más largo. */
export const agrupacion = ({ desde, hasta }) => (diasEntre(desde, hasta) > 62 ? 'month' : 'day')

const fmtDia = new Intl.DateTimeFormat('es-EC', { day: '2-digit', month: 'short', timeZone: 'UTC' })
const fmtMes = new Intl.DateTimeFormat('es-EC', { month: 'short', year: '2-digit', timeZone: 'UTC' })
/** Etiqueta corta de un día o mes 'AAAA-MM-DD'. */
export function etiquetaFecha(fecha, grano = 'day') {
  const [a, m, d] = fecha.split('-').map(Number)
  return (grano === 'month' ? fmtMes : fmtDia).format(new Date(Date.UTC(a, m - 1, d)))
}

/** "01 dic 2026 – 08 dic 2026" */
export function textoPeriodo({ desde, hasta }) {
  const f = new Intl.DateTimeFormat('es-EC', { day: '2-digit', month: 'short', year: 'numeric', timeZone: 'UTC' })
  const a = (x) => f.format(new Date(`${x}T12:00:00Z`))
  return desde === hasta ? a(desde) : `${a(desde)} – ${a(hasta)}`
}

/** Consulta de URL para ver un mes concreto en los informes ('' si es el mes actual). */
export function consultaInformeMes({ anio, mes }, hoy = hoyEc()) {
  const desde = `${anio}-${dos(mes)}-01`
  if (hoy.slice(0, 7) === desde.slice(0, 7)) return ''
  return `?periodo=rango&desde=${desde}&hasta=${finDeMes(anio, mes)}`
}
