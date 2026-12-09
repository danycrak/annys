/**
 * ANNYS · Vista previa al compartir productos (Open Graph) · Fase 7 (P7-08b)
 *
 * Vercel Routing Middleware (funciona con Vite, sin cambiar de framework). Solo actúa en
 * /producto/:id y solo para los robots que generan vistas previas (WhatsApp, Facebook,
 * Telegram, X, Google…), que NO ejecutan JavaScript. Las personas reciben la app normal.
 *
 * - Lee el producto de la vista PÚBLICA catalog_products con la clave publishable
 *   (la misma que ya usa el navegador). Nunca usa service_role ni datos privados.
 * - Si algo falla (sin variables, producto inexistente o inactivo, Supabase caído),
 *   no hace nada y se sirve la página normal.
 * - Solo funciona en el sitio publicado en Vercel; en `npm run dev` no se ejecuta.
 *
 * Variables necesarias en Vercel (las mismas del build): VITE_SUPABASE_URL y VITE_SUPABASE_ANON_KEY.
 */

export const config = {
  matcher: '/producto/:id',
  runtime: 'nodejs',
}

const ROBOTS =
  /whatsapp|facebookexternalhit|facebot|meta-externalagent|twitterbot|telegrambot|slackbot|discordbot|linkedinbot|pinterest|googlebot|bingbot|duckduckbot|yandex|applebot|skypeuripreview|embedly|vkshare/i
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

export const escaparHtml = (t) =>
  String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c])

const precio = (n) =>
  new Intl.NumberFormat('es-EC', { style: 'currency', currency: 'USD' }).format(Number(n))

/** Etiquetas de la vista previa para un producto de la vista catalog_products. */
export function etiquetasProducto(p, { urlPagina, urlSupabase }) {
  const titulo = `${p.name} · ANNYS`
  const texto = [precio(p.sale_price), p.in_stock ? null : 'Agotado', p.description || p.category_name]
    .filter(Boolean)
    .join(' · ')
    .replace(/\s+/g, ' ')
    .slice(0, 200)
  const imagen = p.primary_image_path
    ? `${urlSupabase}/storage/v1/object/public/product-images/${p.primary_image_path.split('/').map(encodeURIComponent).join('/')}`
    : null
  const e = escaparHtml
  return {
    titulo,
    descripcion: texto,
    html: [
      `<meta property="og:type" content="product" />`,
      `<meta property="og:site_name" content="ANNYS" />`,
      `<meta property="og:title" content="${e(titulo)}" />`,
      `<meta property="og:description" content="${e(texto)}" />`,
      `<meta property="og:url" content="${e(urlPagina)}" />`,
      imagen && `<meta property="og:image" content="${e(imagen)}" />`,
      imagen && `<meta property="og:image:alt" content="${e(p.name)}" />`,
      `<meta property="product:price:amount" content="${Number(p.sale_price).toFixed(2)}" />`,
      `<meta property="product:price:currency" content="USD" />`,
      `<meta name="twitter:card" content="${imagen ? 'summary_large_image' : 'summary'}" />`,
      `<link rel="canonical" href="${e(urlPagina)}" />`,
    ]
      .filter(Boolean)
      .join('\n    '),
  }
}

/** Inserta las etiquetas en el index.html (reemplaza título y descripción generales). */
export function insertarEnHtml(html, { titulo, descripcion, html: etiquetas }) {
  return html
    .replace(/\s*<meta (property="og:[^"]*"|name="twitter:[^"]*") content="[^"]*" \/>/g, '')
    .replace(/<title>[^<]*<\/title>/, `<title>${escaparHtml(titulo)}</title>`)
    .replace(/<meta name="description" content="[^"]*" \/>/, `<meta name="description" content="${escaparHtml(descripcion)}" />`)
    .replace('</head>', `    ${etiquetas}\n  </head>`)
}

/**
 * Vercel llama a la función con (request, context): el segundo argumento NO son las variables
 * de entorno, así que se leen siempre de process.env (corrección P11-01, Fase 11).
 */
export default function middleware(request) {
  return generarVistaPrevia(request, process.env)
}

/** Lógica de la vista previa. Recibe las variables aparte para poder probarla. */
export async function generarVistaPrevia(request, entorno) {
  try {
    if (!ROBOTS.test(request.headers.get('user-agent') ?? '')) return undefined
    const url = new URL(request.url)
    const id = url.pathname.split('/').filter(Boolean)[1] ?? ''
    const urlSupabase = (entorno.VITE_SUPABASE_URL ?? '').replace(/\/+$/, '')
    const clave = entorno.VITE_SUPABASE_ANON_KEY ?? ''
    if (!UUID.test(id) || !urlSupabase || !clave) return undefined

    const columnas = 'id,name,description,sale_price,in_stock,category_name,primary_image_path'
    const [respuesta, pagina] = await Promise.all([
      fetch(`${urlSupabase}/rest/v1/catalog_products?select=${columnas}&id=eq.${id}`, {
        headers: { apikey: clave, Authorization: `Bearer ${clave}` },
        signal: AbortSignal.timeout(2500),
      }),
      fetch(new URL('/index.html', url), { signal: AbortSignal.timeout(2500) }),
    ])
    if (!respuesta.ok || !pagina.ok) return undefined
    const [producto] = await respuesta.json()
    if (!producto) return undefined

    const html = insertarEnHtml(await pagina.text(), etiquetasProducto(producto, { urlPagina: `${url.origin}${url.pathname}`, urlSupabase }))
    return new Response(html, {
      headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'public, max-age=0, s-maxage=300' },
    })
  } catch {
    return undefined // ante cualquier error, la página normal
  }
}
