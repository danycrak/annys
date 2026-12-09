/**
 * Exportación CSV en el navegador. Solo contiene lo que la persona ya está viendo
 * (los datos llegan filtrados por RLS y por las funciones de informe).
 * Formato pensado para Excel en español: separador ";", coma decimal y BOM UTF-8.
 */

function celda(valor) {
  if (valor === null || valor === undefined) return ''
  let texto = typeof valor === 'number' ? String(valor).replace('.', ',') : String(valor)
  // Evita que Excel interprete el texto como fórmula.
  if (/^[=+\-@]/.test(texto) && typeof valor !== 'number') texto = `'${texto}`
  return /[";\n\r]/.test(texto) ? `"${texto.replace(/"/g, '""')}"` : texto
}

/** columnas: [{ titulo, valor: (fila) => any }] */
export function aCsv(columnas, filas) {
  const lineas = [columnas.map((c) => celda(c.titulo)).join(';')]
  for (const f of filas) lineas.push(columnas.map((c) => celda(c.valor(f))).join(';'))
  return lineas.join('\r\n')
}

export function descargarCsv(nombre, columnas, filas) {
  const blob = new Blob(['﻿', aCsv(columnas, filas)], { type: 'text/csv;charset=utf-8' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = nombre.endsWith('.csv') ? nombre : `${nombre}.csv`
  document.body.appendChild(a)
  a.click()
  a.remove()
  setTimeout(() => URL.revokeObjectURL(url), 1000)
}

/** Nombre de archivo seguro: "annys-resumen-2026-12-01_2026-12-08.csv" */
export function nombreArchivo(tipo, { desde, hasta }, extra = '') {
  const limpio = (t) =>
    t
      .normalize('NFD')
      .replace(/[̀-ͯ]/g, '')
      .replace(/[^a-zA-Z0-9]+/g, '-')
      .replace(/^-|-$/g, '')
      .toLowerCase()
  return `annys-${limpio(tipo)}${extra ? `-${limpio(extra)}` : ''}-${desde}_${hasta}.csv`
}
