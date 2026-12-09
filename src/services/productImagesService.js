import { PRODUCT_IMAGES_BUCKET, requireSupabase } from '@/lib/supabase.js'

/**
 * Fotos de productos en Supabase Storage (bucket product-images) + tabla product_images.
 * Ruta obligatoria: {seller_id}/{product_id}/{uuid}.{ext}. La base y las políticas de Storage
 * comprueban que el usuario sea el dueño del producto (o el admin) y que la ruta corresponda.
 * Nunca se guarda la imagen en la base (ni en Base64): solo la ruta del archivo.
 */

export const FOTOS = {
  maxPorProducto: 8,
  maxBytes: 5 * 1024 * 1024,
  tipos: ['image/jpeg', 'image/png', 'image/webp'],
  ladoMax: 1600,
}

const db = () => requireSupabase()
const bucket = () => db().storage.from(PRODUCT_IMAGES_BUCKET)

/** Comprueba la "firma" real del archivo (no solo la extensión). */
async function tipoReal(archivo) {
  const b = new Uint8Array(await archivo.slice(0, 12).arrayBuffer())
  if (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return 'image/jpeg'
  if (b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47) return 'image/png'
  const txt = String.fromCharCode(...b)
  if (txt.startsWith('RIFF') && txt.slice(8, 12) === 'WEBP') return 'image/webp'
  return null
}

/** Devuelve null si el archivo es válido o un mensaje de error para la persona. */
export async function validarFoto(archivo) {
  if (!FOTOS.tipos.includes(archivo.type)) return `«${archivo.name}»: usa JPG, PNG o WebP.`
  if (archivo.size > FOTOS.maxBytes) return `«${archivo.name}» pesa más de 5 MB.`
  const real = await tipoReal(archivo)
  if (!real || real !== (archivo.type === 'image/jpg' ? 'image/jpeg' : archivo.type))
    return `«${archivo.name}» no es una imagen válida.`
  return null
}

/**
 * Reduce la foto a 1600 px como máximo y la convierte a WebP para que cargue rápido.
 * Si el navegador no puede, se sube el archivo original (ya validado).
 */
async function optimizar(archivo) {
  try {
    const imagen = await createImageBitmap(archivo)
    const escala = Math.min(1, FOTOS.ladoMax / Math.max(imagen.width, imagen.height))
    const lienzo = document.createElement('canvas')
    lienzo.width = Math.round(imagen.width * escala)
    lienzo.height = Math.round(imagen.height * escala)
    lienzo.getContext('2d').drawImage(imagen, 0, 0, lienzo.width, lienzo.height)
    imagen.close?.()
    const blob = await new Promise((ok) => lienzo.toBlob(ok, 'image/webp', 0.85))
    if (blob && blob.type === 'image/webp' && blob.size < archivo.size) return { blob, tipo: 'image/webp', ext: 'webp' }
  } catch (error) {
    console.warn('No se pudo optimizar la foto; se sube la original.', error)
  }
  const ext = archivo.type === 'image/png' ? 'png' : archivo.type === 'image/webp' ? 'webp' : 'jpg'
  return { blob: archivo, tipo: archivo.type, ext }
}

/**
 * Sube una foto y la registra. Si el registro falla, borra el archivo subido (sin huérfanos).
 * esPrincipal: true para la primera foto del producto.
 */
export async function subirFoto({ sellerId, productId, archivo, esPrincipal, orden }) {
  const { blob, tipo, ext } = await optimizar(archivo)
  const ruta = `${sellerId}/${productId}/${crypto.randomUUID()}.${ext}`
  const { error: errorSubida } = await bucket().upload(ruta, blob, { contentType: tipo, upsert: false })
  if (errorSubida) throw Object.assign(new Error(errorSubida.message), { origen: 'storage', causa: errorSubida })

  const { data, error } = await db()
    .from('product_images')
    .insert({ product_id: productId, storage_path: ruta, is_primary: esPrincipal, sort_order: orden })
    .select('id')
    .single()
  if (error) {
    await bucket().remove([ruta])
    throw error
  }
  return data.id
}

/** Marca la foto principal (una sola por producto, en un paso). */
export async function elegirPrincipal(imageId) {
  const { error } = await db().rpc('set_primary_product_image', { p_image_id: imageId })
  if (error) throw error
}

/** Guarda el nuevo orden (lista completa de ids del producto). */
export async function reordenarFotos(productId, ids) {
  const { error } = await db().rpc('reorder_product_images', { p_product_id: productId, p_image_ids: ids })
  if (error) throw error
}

/**
 * Elimina la foto: primero el registro (deja de mostrarse) y luego el archivo.
 * Si era la principal, la siguiente pasa a ser principal.
 */
export async function eliminarFoto(foto, restantes) {
  const { data, error } = await db().from('product_images').delete().eq('id', foto.id).select('id')
  if (error) throw error
  if (!data?.length) throw Object.assign(new Error('Sin permiso'), { code: '42501' })
  const { error: errorArchivo } = await bucket().remove([foto.storage_path])
  if (errorArchivo) console.warn('La foto se quitó del producto, pero el archivo no se pudo borrar.', errorArchivo)
  if (foto.is_primary && restantes.length) await elegirPrincipal(restantes[0].id)
}

export function mensajeErrorFoto(error) {
  const texto = `${error?.message ?? ''} ${error?.hint ?? ''}`
  if (/m[aá]ximo 8/i.test(texto)) return 'Un producto admite como máximo 8 fotos.'
  if (/ruta/i.test(texto)) return 'La foto no corresponde a este producto.'
  if (/mime|type/i.test(texto)) return 'Formato no permitido. Usa JPG, PNG o WebP.'
  if (/size|large|exceed/i.test(texto)) return 'La foto pesa más de 5 MB.'
  if (error?.code === '42501' || /security|unauthorized|permission/i.test(texto))
    return 'No tienes permiso para modificar las fotos de este producto.'
  return 'No se pudo procesar la foto. Revisa tu conexión e inténtalo de nuevo.'
}
