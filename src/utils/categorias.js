/** Reglas de datos de una categoría (iguales a las restricciones de la base, Fase 5). */
export const LIMITES_CATEGORIA = { nombreMin: 2, nombreMax: 60, descripcionMax: 300 }

/** Quita espacios al inicio y al final y deja uno solo entre palabras. */
export function normalizarNombre(texto) {
  return String(texto ?? '').trim().replace(/\s+/g, ' ')
}

/** Clave de comparación: sin mayúsculas (la base lo exige) y sin tildes (solo aviso). */
const sinMayusculas = (t) => normalizarNombre(t).toLocaleLowerCase('es')
const sinTildes = (t) => sinMayusculas(t).normalize('NFD').replace(/[̀-ͯ]/g, '')

/**
 * Valida el formulario. existentes: todas las categorías (el admin las ve todas).
 * Devuelve { datos, errores, aviso }: datos ya normalizados para guardar.
 */
export function validarCategoria(form, existentes = [], idActual = null) {
  const name = normalizarNombre(form.name)
  const description = String(form.description ?? '').trim() || null
  const icon = form.icon || null
  const errores = {}
  let aviso = null

  const otras = existentes.filter((c) => c.id !== idActual)
  if (!name) errores.name = 'El nombre es obligatorio.'
  else if (name.length < LIMITES_CATEGORIA.nombreMin) errores.name = `Usa al menos ${LIMITES_CATEGORIA.nombreMin} caracteres.`
  else if (name.length > LIMITES_CATEGORIA.nombreMax) errores.name = `Usa como máximo ${LIMITES_CATEGORIA.nombreMax} caracteres.`
  else {
    const igual = otras.find((c) => sinMayusculas(c.name) === sinMayusculas(name))
    if (igual) errores.name = `Ya existe la categoría «${igual.name}»${igual.active ? '' : ' (inactiva: puedes reactivarla)'}.`
    else {
      const parecida = otras.find((c) => sinTildes(c.name) === sinTildes(name))
      if (parecida) aviso = `Ya existe «${parecida.name}», que solo se diferencia por las tildes. ¿Seguro que es otra categoría?`
    }
  }
  if (description && description.length > LIMITES_CATEGORIA.descripcionMax)
    errores.description = `Usa como máximo ${LIMITES_CATEGORIA.descripcionMax} caracteres.`

  return { datos: { name, description, icon }, errores, aviso }
}
