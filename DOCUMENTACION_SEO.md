# SEO y vista previa al compartir · Fase 7

ANNYS es una aplicación React + Vite: la página se arma en el navegador. Esto tiene consecuencias que se dicen
con claridad: **no es SEO avanzado** (no hay renderizado en servidor de todas las páginas).

## Lo que hay

| Pieza | Dónde | Para quién |
|---|---|---|
| Título, descripción, enlace canónico y Open Graph por página y por producto | `src/hooks/useMetadatos.js` | Google (ejecuta JavaScript) y la pestaña del navegador |
| Datos estructurados schema.org `Product` (precio, moneda, disponibilidad, fotos, vendedor) | Detalle del producto | Google |
| Metadatos generales de ANNYS | `index.html` | Todos, como respaldo |
| `robots.txt` (permite la tienda; excluye panel, login y páginas internas) | `public/robots.txt` | Buscadores |
| **Vista previa del producto al compartir** (título, precio, descripción y **foto**) | `middleware.js` (Vercel Routing Middleware) | WhatsApp, Facebook, Telegram, X, Google… |
| URLs limpias: `/producto/<id>`, `/catalogo?categoria=…` | Rutas | Todos |
| Carga diferida de imágenes y fotos optimizadas a WebP de 1600 px o menos | Tarjetas y galería (Fases 4 y 6) | Rendimiento |

## Cómo funciona `middleware.js`

- Solo actúa en `/producto/:id` y solo cuando quien pide la página es un robot de vista previa (por su
  *user-agent*). Las personas reciben la app normal, sin demora extra.
- Lee el producto de la vista **pública** `catalog_products` con la clave publishable (la misma del navegador).
  No usa `service_role`.
- Escribe en la página el título, la descripción con precio, la foto principal y la URL. Si el producto está
  agotado, lo dice.
- Si algo falla (producto inactivo o inexistente, Supabase sin respuesta en 2,5 s, faltan variables), no hace nada
  y se sirve la página normal.

**Requisitos al publicar en Vercel:** el proyecto debe tener las variables `VITE_SUPABASE_URL` y
`VITE_SUPABASE_ANON_KEY` (las mismas del build). En `npm run dev` el middleware no se ejecuta.

**Verificado:** con una simulación local (12 de 12 pruebas: robot de WhatsApp, persona, inactivo, id inválido, sin
variables, Supabase caído, agotado, escape de HTML).
**Pendiente:** probarlo en el sitio publicado. Pega el enlace de un producto en WhatsApp, o usa el depurador de
Facebook (Sharing Debugger).

## Pendiente o fuera de alcance (propuesta aparte si se quiere)

- `sitemap.xml` dinámico con todos los productos: requiere una función en Vercel. No se hizo.
- Renderizado en servidor de toda la tienda (por ejemplo, migrar a un framework con SSR): es un cambio de
  arquitectura. No se recomienda por ahora.
- Las páginas de catálogo y portada comparten la vista previa general de ANNYS (sin foto propia), porque
  `og:image` debe ser una dirección absoluta y el dominio aún no está definido.
