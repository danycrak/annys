/**
 * ANNYS · Service worker (Fase 12, PWA).
 *
 * Reglas de caché (ver DOCUMENTACION_PWA.md):
 *  1. Archivos de la app (index.html, /assets/* con hash, íconos): se guardan al instalar.
 *  2. Páginas: primero la red; sin conexión se abre la app guardada (que muestra "Sin conexión").
 *  3. Fotos PÚBLICAS del catálogo (bucket product-images): copia rápida con tope de FOTOS_MAX,
 *     y siempre se actualiza en segundo plano.
 *  4. Todo lo demás de Supabase (/rest, /auth, /functions, Storage privado) y cualquier petición
 *     que no sea GET: NUNCA se guarda. Los datos privados siempre se leen en vivo.
 *
 * Al compilar (npm run build), vite.config.js reemplaza los tres marcadores de abajo.
 */
const VERSION = '__ANNYS_VERSION__'
const ARCHIVOS = self.__ANNYS_ARCHIVOS__ ?? []
const ORIGEN_SUPABASE = '__ANNYS_SUPABASE__'

const CACHE_APP = `annys-app-${VERSION}`
const CACHE_FOTOS = 'annys-fotos-v1'
const FOTOS_MAX = 150
const RUTA_FOTOS = '/storage/v1/object/public/product-images/'

self.addEventListener('install', (evento) => {
  evento.waitUntil(
    caches.open(CACHE_APP).then((cache) =>
      cache.addAll(['/index.html', ...ARCHIVOS].map((url) => new Request(url, { cache: 'reload' }))),
    ),
  )
})

self.addEventListener('activate', (evento) => {
  evento.waitUntil(
    caches
      .keys()
      .then((claves) =>
        Promise.all(claves.filter((c) => c.startsWith('annys-app-') && c !== CACHE_APP).map((c) => caches.delete(c))),
      )
      .then(() => self.clients.claim()),
  )
})

// La app pide activar la versión nueva cuando la persona pulsa "Actualizar".
self.addEventListener('message', (evento) => {
  if (evento.data?.tipo === 'ACTIVAR') self.skipWaiting()
})

self.addEventListener('fetch', (evento) => {
  const { request } = evento
  if (request.method !== 'GET') return
  const url = new URL(request.url)

  // Páginas de la app (navegación): red primero, la app guardada si no hay conexión.
  if (request.mode === 'navigate' && url.origin === self.location.origin) {
    evento.respondWith(fetch(request).catch(() => caches.match('/index.html', { cacheName: CACHE_APP })))
    return
  }

  // Archivos propios de la app: caché primero (sus nombres cambian en cada versión).
  if (url.origin === self.location.origin && (url.pathname.startsWith('/assets/') || url.pathname.startsWith('/icons/'))) {
    evento.respondWith(desdeCache(request, CACHE_APP))
    return
  }

  // Fotos públicas del catálogo. Nada más de Supabase entra en caché.
  if (url.origin === ORIGEN_SUPABASE && url.pathname.startsWith(RUTA_FOTOS) && !url.search) {
    evento.respondWith(fotoPublica(evento, url))
  }
  // Cualquier otra petición sigue su camino normal por la red, sin tocar la caché.
})

async function desdeCache(request, nombre) {
  const guardada = await caches.match(request, { cacheName: nombre })
  if (guardada) return guardada
  const respuesta = await fetch(request)
  if (respuesta.ok) {
    const copia = respuesta.clone()
    caches.open(nombre).then((cache) => cache.put(request, copia))
  }
  return respuesta
}

async function fotoPublica(evento, url) {
  const cache = await caches.open(CACHE_FOTOS)
  const clave = url.href
  const guardada = await cache.match(clave)
  // Petición CORS sin credenciales: la respuesta no es "opaca" y ocupa su tamaño real.
  const deRed = fetch(clave, { mode: 'cors', credentials: 'omit' }).then(async (respuesta) => {
    if (respuesta.ok) {
      await cache.put(clave, respuesta.clone())
      await recortar(cache)
    }
    return respuesta
  })
  if (guardada) {
    evento.waitUntil(deRed.catch(() => undefined))
    return guardada
  }
  return deRed.catch(() => fetch(evento.request))
}

async function recortar(cache) {
  const claves = await cache.keys()
  for (const clave of claves.slice(0, Math.max(0, claves.length - FOTOS_MAX))) await cache.delete(clave)
}
