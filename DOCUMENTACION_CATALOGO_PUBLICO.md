# Catálogo público · Fase 7

Todo funciona **sin iniciar sesión** y con datos reales de Supabase.

## Rutas públicas

| Ruta | Qué muestra |
|---|---|
| `/` | Portada: buscador, destacados (solo si un vendedor marcó «Destacado»), recién llegados, categorías, **Nuestros vendedores**, «Comprar en ANNYS es fácil» y pie |
| `/catalogo` | Catálogo con búsqueda, filtros, orden y «Ver más productos» (24 por página) |
| `/catalogo?categoria=<id>&vendedor=<id>&q=<texto>&min=<n>&max=<n>&disponibilidad=todos&orden=nombre` | Cualquier combinación de filtros. La dirección se puede compartir |
| `/producto/:id` | Detalle del producto. Dirección única y compartible |

## Qué se publica

Un producto aparece si: está **activo**, su vendedor está **activo** y su categoría está **activa** (o no tiene).
Esta regla vive en la vista `catalog_products`, no en la pantalla.

- **Disponibles** (stock > 0): se muestran siempre.
- **Agotados**: ocultos por defecto. Con el filtro «Disponibilidad → Incluir agotados» aparecen marcados **Agotado**,
  nunca como disponibles, con el botón «Preguntar por disponibilidad». Su enlace directo muestra la ficha marcada «Agotado».
- **Inactivos**: no existen para el público (ni en la pantalla ni en la API).

## Búsqueda, filtros y orden

| Función | Detalle |
|---|---|
| Búsqueda | Nombre **y** descripción, sin distinguir mayúsculas; los caracteres especiales (`%`, `_`, `,`, comillas, `*`) se buscan literalmente |
| Categoría | Chips con las categorías activas de la base (`CategoriasContext`) |
| Vendedor | Solo vendedores con productos publicados (vista `public_seller_contacts`) |
| Disponibilidad | Solo disponibles (por defecto) / Incluir agotados |
| Precio | Desde / Hasta en USD; se aplica con «Aplicar» (no consulta en cada tecla). Avisa si el mínimo es mayor que el máximo |
| Orden | Novedades, precio menor a mayor, precio mayor a menor, nombre (A–Z) |
| Limpiar filtros | Vuelve al catálogo completo |
| Resultados | «N productos» en vivo; paginación de 24 con «Ver más productos» |

En el celular, los filtros se pliegan bajo el botón «Filtros y orden (n)», para que los productos se vean enseguida.

## Tarjeta y detalle

- **Tarjeta:** foto principal (cuadrada, carga diferida), categoría, nombre, descripción breve (2 líneas), vendedor,
  precio, «Disponible»/«Agotado» y botón de WhatsApp.
- **Detalle:** galería, nombre, precio, disponibilidad, vendedor con «Ver todos sus productos», WhatsApp, «Compartir»
  (menú del celular) o «Copiar enlace», descripción completa y «También te puede gustar» (misma categoría).

## Qué nunca llega al navegador del público

Costo, margen, ganancia, gastos, ventas, stock exacto, stock mínimo, movimientos, correos y teléfonos personales.
El público solo puede leer las vistas `catalog_products`, `catalog_product_images`, `public_seller_contacts` y las
categorías activas. Las tablas privadas responden «permission denied». Lo comprueban las pruebas S01 a S12 de
`PRUEBAS_FASE_7.md`, incluida la revisión de todas las respuestas de red.

## Archivos

- Servicio: `src/services/catalogService.js` (`listCatalogProducts`, `getCatalogProduct`,
  `listCatalogProductImages`, `listSellerContacts`, `ORDENES`, `DISPONIBILIDAD`, `aPrecio`).
- Componentes: `components/catalog/` (`FilterBar`, `ProductCard`, `ProductGrid`, `ProductGallery`, `WhatsAppButton`,
  `whatsappMensaje.js`).
- Páginas: `pages/HomePage.jsx`, `pages/catalog/CatalogPage.jsx`, `pages/catalog/ProductDetailPage.jsx`.
- Base: migración `20261208120000_catalogo_publico_fase7.sql` y paquete `supabase/auditoria/05_aplicar_fase7_catalogo.sql`.
