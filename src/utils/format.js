import { MONEDA } from '@/config/catalog.js'

const formateador = new Intl.NumberFormat(MONEDA.locale, {
  style: 'currency',
  currency: MONEDA.codigo,
})

export function formatearPrecio(valor) {
  return formateador.format(Number(valor) || 0)
}
