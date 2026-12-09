import { useEffect } from 'react'
import { BRAND } from '@/config/brand.js'

/**
 * Metadatos de la página (Fase 7): título, descripción, enlace canónico, Open Graph y,
 * opcionalmente, datos estructurados schema.org (JSON-LD).
 *
 * Importante: esto se aplica en el navegador. Google lo lee porque ejecuta JavaScript;
 * WhatsApp y Facebook NO: para ellos la vista previa de /producto/:id la escribe
 * middleware.js en Vercel (ver DOCUMENTACION_SEO.md).
 */
export const TITULO_BASE = `${BRAND.nombre} – ${BRAND.eslogan}`
export const DESCRIPCION_BASE =
  'ANNYS – Tu bazar online. Tecnología, bolsos, accesorios y joyería en un solo lugar. Consulta por WhatsApp directamente al vendedor.'

function meta(atributo, clave, valor) {
  let el = document.head.querySelector(`meta[${atributo}="${clave}"]`)
  if (!valor) {
    el?.remove()
    return
  }
  if (!el) {
    el = document.createElement('meta')
    el.setAttribute(atributo, clave)
    document.head.appendChild(el)
  }
  el.setAttribute('content', valor)
}

function canonico(url) {
  let el = document.head.querySelector('link[rel="canonical"]')
  if (!el) {
    el = document.createElement('link')
    el.setAttribute('rel', 'canonical')
    document.head.appendChild(el)
  }
  el.setAttribute('href', url)
}

function datosEstructurados(datos) {
  document.getElementById('datos-estructurados')?.remove()
  if (!datos) return
  const el = document.createElement('script')
  el.type = 'application/ld+json'
  el.id = 'datos-estructurados'
  el.textContent = JSON.stringify(datos)
  document.head.appendChild(el)
}

function aplicar({ titulo, descripcion, ruta, imagen, tipo, jsonLd }) {
  const tituloCompleto = titulo ? `${titulo} · ${BRAND.nombre}` : TITULO_BASE
  const desc = (descripcion || DESCRIPCION_BASE).replace(/\s+/g, ' ').trim().slice(0, 160)
  const url = `${window.location.origin}${ruta ?? window.location.pathname}`
  document.title = tituloCompleto
  meta('name', 'description', desc)
  canonico(url)
  meta('property', 'og:title', tituloCompleto)
  meta('property', 'og:description', desc)
  meta('property', 'og:url', url)
  meta('property', 'og:type', tipo ?? 'website')
  meta('property', 'og:image', imagen ?? `${window.location.origin}/icons/icon-512.png`)
  meta('name', 'twitter:card', imagen ? 'summary_large_image' : 'summary')
  datosEstructurados(jsonLd)
}

/** Aplica los metadatos mientras la página está montada y vuelve a los generales al salir. */
export function useMetadatos(datos) {
  const clave = JSON.stringify(datos ?? null)
  useEffect(() => {
    if (!datos) return undefined
    aplicar(datos)
    return () => aplicar({ ruta: '/' })
    // La clave resume los datos.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [clave])
}
