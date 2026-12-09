# ARQUITECTURA.md · Arquitectura tecnológica de ANNYS

## 1. Visión general

ANNYS es una **SPA (Single Page Application)** en React que se comunica directamente con
**Supabase** (PostgreSQL + Auth + Storage). No hay un servidor propio intermedio: la seguridad
se aplica **dentro de la base de datos** con Row Level Security (RLS), de modo que aunque
alguien manipule el frontend, PostgreSQL solo le entrega las filas que su rol permite.

```mermaid
flowchart LR
  C[Cliente sin cuenta<br/>navegador o móvil] -->|HTTPS| V[Vercel<br/>React + Vite estático]
  S[Vendedor / Admin<br/>con sesión] -->|HTTPS| V
  V -->|supabase-js<br/>anon key + JWT| API[Supabase API]
  API --> AUTH[Supabase Auth]
  API --> DB[(PostgreSQL<br/>con RLS)]
  API --> ST[Supabase Storage<br/>imágenes]
  C -.->|wa.me| WA[WhatsApp del vendedor]
  APP[App Android<br/>Capacitor] -.->|mismo código web| API
```

## 2. Decisiones y justificación

| Decisión | Por qué |
|---|---|
| React + Vite + JavaScript | Arranque y recarga muy rápidos, ecosistema amplio, curva de aprendizaje baja. JavaScript (sin TypeScript) por requisito del proyecto. |
| React Router (modo librería, `BrowserRouter`) | Rutas públicas y privadas con layouts anidados; suficiente para una SPA sin servidor. |
| CSS propio con variables (sin framework) | Control total de la identidad de marca, sin dependencias pesadas; los tokens viven en un solo archivo. |
| Lucide React | Íconos lineales consistentes y livianos (solo se empaquetan los que se usan). |
| Supabase | Postgres administrado + autenticación + almacenamiento + RLS en un solo servicio con capa gratuita. |
| **Una sola base de datos** | Requisito del proyecto. Facilita reportes globales del admin y evita duplicar esquemas. La separación entre vendedores se hace con RLS por `vendedor_id`. |
| RLS como frontera de seguridad | El frontend usa solo la clave pública (`anon`). Toda regla de "quién ve qué" se escribe como política SQL. |
| Costo dentro de `products`, catálogo por vistas | (Fase 2, base real.) El costo se guarda en `products.cost_price`. El público tiene permiso de lectura por columna en `products` **sin** `cost_price` (así estaba en producción y se conservó), pero la app usa la vista `catalog_products`, que además oculta el stock exacto y lo inactivo. Los vendedores solo ven sus propias filas por RLS. |
| Base existente + migraciones incrementales | La base de producción se creó antes desde el SQL Editor. No se recrea: se documenta con una migración "línea base" (ya aplicada) y se corrige con migraciones incrementales e idempotentes. Detalle en `AUDITORIA_FASE_2.md`. |
| Vercel | Despliegue automático desde GitHub, HTTPS y CDN. `vercel.json` ya reescribe todas las rutas a `index.html` para que React Router funcione al recargar. |
| Capacitor (futuro) | Empaqueta el mismo `dist/` como app Android sin reescribir la interfaz. Por eso las fuentes son locales y no se usan APIs exclusivas del navegador de escritorio. |
| Fuentes auto-alojadas (`@fontsource`) | Funcionan sin conexión dentro de Capacitor y no envían datos a terceros. |

## 3. Capas del frontend

```
src/
├── assets/brand/     Logo oficial (original y versión web)
├── components/       Componentes reutilizables
│   ├── layout/       Header, Footer, Logo
│   ├── ui/           Button, FormField (piezas genéricas)
│   └── products/     ProductCard (piezas del dominio)
├── config/           brand.js, env.js, catalog.js (constantes y variables de entorno)
├── context/          Estado global (AuthContext en la fase de autenticación)
├── hooks/            Hooks propios (useMediaQuery, luego useAuth, useProductos…)
├── layouts/          PublicLayout (luego PanelLayout para vendedores/admin)
├── pages/            Una página por ruta
├── routes/           AppRouter.jsx y paths.js
├── lib/              supabase.js (cliente único de Supabase)
├── services/         Funciones de acceso a datos (catálogo, categorías, diagnóstico…)
├── styles/           variables.css, base.css, utilities.css, fonts.js
└── utils/            Funciones puras (formato de precios, enlaces de WhatsApp)
```

Reglas de dependencia:

1. `pages` usan `components`, `hooks` y `services`; nunca llaman a Supabase directamente.
2. `services` es la única capa que importa el cliente de Supabase (`@/lib/supabase.js`).
3. `components/ui` no conoce el dominio (no sabe qué es un producto).
4. Los colores y medidas salen solo de `styles/variables.css`.
5. Importaciones con el alias `@/` (configurado en `vite.config.js`).

## 4. Roles y permisos

| Rol | Cómo se identifica | Qué puede hacer |
|---|---|---|
| Visitante (`anon`) | Sin sesión | Leer categorías activas y las vistas `catalog_products`, `catalog_product_images`, `public_seller_contacts` (y columnas públicas de productos activos). Nada más. |
| Vendedor (`seller`) | Sesión de Supabase Auth + `profiles.role = 'seller'` y `active = true` | Administrar **sus** productos, imágenes, inventario, ventas, gastos y cierres. |
| Administrador (`admin`) | Sesión + `profiles.role = 'admin'` y `active = true` (Daniel) | Todo lo anterior para cualquier vendedor, más categorías, usuarios y auditoría. |

- El rol vive en `profiles.role` (texto con CHECK `admin`/`seller`) y se consulta con `current_user_role()`, `is_admin()` e `is_active_user()` (`security definer`). Un perfil inactivo no tiene rol: pierde el acceso.
- Un trigger impide que un usuario que no es admin cambie su `role`, `active` o `email`, aunque manipule la petición.
- Los usuarios nuevos nacen como vendedor **inactivo**: el admin los activa.
- Siempre debe quedar al menos un administrador activo.

## 5. Modelo de datos (base real auditada y corregida en la fase 2)

Detalle completo y diagrama en [`supabase/ERD.md`](supabase/ERD.md). Tablas:

`profiles`, `categories`, `products`, `product_images`, `inventory_movements`, `sales`,
`sale_items`, `expenses`, `monthly_closings`, `ai_insights`, `audit_logs`.

### Capas de seguridad en la base de datos

1. **GRANT por rol y columna**: el público no tiene permiso sobre tablas privadas; los usuarios
   solo pueden actualizar columnas concretas (por ejemplo, en `sales` solo cliente, método, notas y
   monto pagado; en `products` nunca `stock` ni `seller_id`).
2. **RLS en las 11 tablas**: cada vendedor solo ve y modifica filas con `seller_id = auth.uid()`;
   el admin ve todo.
   Una política **restrictiva** adicional exige perfil activo en todas las tablas privadas.
3. **Triggers de negocio**: bloquean cambios de rol, estado o correo a quien no es admin,
   registran el stock inicial, recalculan el estado de pago, bloquean meses cerrados,
   mantienen `updated_at` y escriben la bitácora.
4. **Funciones RPC transaccionales** (`security definer`, `search_path` vacío) que validan quién
   llama: `adjust_inventory`, `create_sale`, `return_sale`, `close_month`.
5. **Vistas públicas** con columnas seleccionadas para el catálogo.

### Operaciones críticas

| Operación | Cómo se garantiza la consistencia |
|---|---|
| Venta | `create_sale` bloquea los productos, valida stock, crea cabecera + detalle + movimientos y descuenta stock en una sola transacción. Si algo falla, no se guarda nada. |
| Doble envío | `client_request_id` (UUID que genera la app) es único por vendedor: reenviar la misma venta devuelve la existente sin descontar stock otra vez. |
| Costo histórico | `sale_items` copia nombre, precio y costo del producto al momento de la venta. |
| Devolución / anulación | `return_sale` repone el stock con movimientos `return` y marca la venta como `returned` o `cancelled` (no se borra). |
| Estado de pago | Se calcula a partir de `amount_paid` (≤ total): `pending`, `partial` o `paid`, también al registrar un pago después. |
| Cierre mensual | `close_month` guarda una fotografía inmutable; después no se aceptan ventas ni gastos con fecha de ese mes. Zona horaria: `America/Guayaquil`. |
| Borrado | La app no puede borrar productos, ventas, detalle, movimientos, cierres ni bitácora (se desactivan o se anulan). Las claves foráneas son `ON DELETE RESTRICT`. |
| Auditoría | Triggers registran altas, cambios y bajas en `audit_logs` (`old_data`, `new_data`, usuario e IP). Solo el admin la lee. |

### Storage

Bucket público `product-images` (5 MB, JPEG/PNG/WebP). Ruta `{seller_id}/{product_id}/{archivo}`.
Subir, reemplazar y borrar solo si la ruta corresponde a un producto del usuario (o si es admin).
Al ser público, cualquiera con la URL exacta puede ver una foto; las rutas usan UUID y no son adivinables.

## 5 bis. Autenticación y rutas (Fase 3)

| Pieza | Archivo |
|---|---|
| Estado de sesión, perfil y rol | `src/context/AuthContext.jsx` + `src/hooks/useAuth.js` |
| Llamadas a Supabase Auth | `src/services/authService.js` |
| Perfil propio | `src/services/profileService.js` |
| Protección de rutas | `src/components/auth/ProtectedRoute.jsx` |
| Área privada | `src/layouts/PanelLayout.jsx` |

```mermaid
flowchart LR
  A[Abrir ruta privada] --> B{¿Sesión?}
  B -- no --> L[/login/]
  B -- sí --> C{¿Perfil activo?}
  C -- no --> I[/cuenta-inactiva/]
  C -- sí --> D{¿Rol permitido?}
  D -- no --> X[/acceso-denegado/]
  D -- sí --> P[Panel]
```

Rutas: públicas (`/`, `/guia-de-estilo`, `/diagnostico`, `/login`, `/recuperar-password`,
`/restablecer-password`), `admin` (`/admin`), `seller` y `admin` (`/seller`), cualquier usuario
activo (`/perfil`). Las páginas privadas se cargan con `React.lazy` solo al iniciar sesión.

## 5 ter. Interfaz (Fase 4)

```
src/
  components/ui/        genéricos (Button, Alert, Badge, States, Modal, ConfirmDialog, DataTable, StatCard…)
  components/catalog/   catálogo público (ProductCard, ProductGrid, FilterBar, ProductGallery, WhatsAppButton…)
  components/panel/     área privada (Sidebar, MobileNavbar, filtros, bloques del resumen)
  pages/catalog/        CatalogPage, ProductDetailPage
  pages/panel/          Productos, Inventario, Ventas, Gastos, Informes (solo lectura)
  pages/admin/          AdminDashboard, TeamPage
  services/panelService.js   lecturas del panel (RLS filtra por usuario)
  hooks/useDatos.js, useFiltrosPanel.js, useToast.js
```

Rutas nuevas: públicas `/catalogo`, `/producto/:id`; privadas `/admin/equipo` (admin) y `/panel/productos`,
`/panel/inventario`, `/panel/ventas`, `/panel/gastos`, `/panel/informes` (vendedor y admin). Los filtros viven
en la URL. Las páginas privadas y las internas (`/guia-de-estilo`, `/diagnostico`) se cargan bajo demanda.
Detalle en `DOCUMENTACION_UI_UX.md` y `COMPONENTES.md`.

## 5 quater. Categorías dinámicas (Fase 5)

- Fuente única: la tabla `categories` (id, name, description, icon, active, created_at, updated_at). No hay
  categorías escritas en el código; `iconoCategoria.js` solo contiene la lista de dibujos que se pueden elegir.
- `CategoriasContext` carga una vez las categorías **activas** y las comparte con el menú, la portada y el
  catálogo. La página `/admin/categorias` llama a `recargar()` después de cada cambio.
- Permisos en la base:
  - `categories_admin_manage`: solo el admin escribe.
  - `categories_public_read` y `categories_authenticated_read`: el resto ve solo las activas.
  - `categories_seller_read_own_used` (Fase 5): la vendedora lee las inactivas que usan sus productos.
  - Nadie tiene DELETE; `products.category_id` tiene ON DELETE RESTRICT.
- Trigger `products_category_must_be_active`: impide asignar una categoría inactiva a un producto nuevo o al cambiar
  la categoría. Los productos que ya la tienen no se tocan.
- Una categoría inactiva oculta sus productos del catálogo público (vista `catalog_products`, sin cambios).
  Detalle en `DOCUMENTACION_CATEGORIAS.md`.

## 5 quinquies. Productos, fotos e inventario (Fase 6)

- **Escrituras de productos** directas a `products` con RLS (dueña o admin). `seller_id` y `stock` no se pueden
  cambiar desde la app (sin permiso de columna); el stock solo cambia con `adjust_inventory` (y con las funciones
  de ventas en la Fase 7), que bloquea la fila y guarda el movimiento con su responsable (`created_by`).
- **Fotos**: Storage `product-images/{seller}/{product}/{uuid}.webp` + fila en `product_images` (solo la ruta).
  Misma regla de permisos en Storage y en la tabla (`can_manage_product_image`) y trigger de ruta y máximo 8 fotos.
  Foto principal y orden con funciones `security invoker` (respetan RLS).
- **Público**: solo vistas `catalog_*`; sin lectura directa de `products` ni `product_images` (P6-01).
- **Frontend**: servicios `productsService`, `productImagesService`, `inventoryService`; componentes en
  `components/products/`; rutas `/panel/productos/nuevo` y `/panel/productos/:id`. Detalle en
  `DOCUMENTACION_PRODUCTOS.md`, `DOCUMENTACION_INVENTARIO.md` y `DOCUMENTACION_STORAGE.md`.

## 5 sexies. Catálogo público y WhatsApp (Fase 7)

- **Público sin sesión:** solo lee las vistas `catalog_products`, `catalog_product_images` y `public_seller_contacts`,
  más las categorías activas. Las vistas son de `postgres` con `security_barrier`: filtran filas publicadas y columnas
  públicas. Las tablas privadas responden «permission denied».
- **`public_seller_contacts` (Fase 7):** solo vendedores activos con productos publicados; columnas `id`, `full_name`,
  `whatsapp_number` y `categories`.
- **WhatsApp:** el número sale del vendedor dueño del producto (`catalog_products.seller_whatsapp`), se normaliza en
  `utils/whatsapp.js` y nunca se escribe en el código. Abrir el chat no escribe en la base.
- **SEO:** metadatos en el navegador (`hooks/useMetadatos.js`), schema.org `Product` y `robots.txt`. La vista previa
  para los robots de WhatsApp y Facebook la genera `middleware.js` (Vercel Routing Middleware, runtime Node.js):
  lee la vista pública con la clave publishable. Detalle en `DOCUMENTACION_SEO.md`.

## 5 septies. Ventas, pagos y devoluciones (Fase 8)

- **Escrituras solo por funciones** `security definer` con `search_path` vacío:
  - Ventas: `create_sale`.
  - Pagos: `register_payment`, `void_payment`.
  - Devoluciones: `return_sale_items`, `cancel_sale` (y la compatible `return_sale`).
  - Lógica común: `process_sale_return` y `recalc_sale_paid`, cerradas a la app.
  - Cada función valida identidad, rol, propiedad, estado, cantidades, importes, fechas y meses cerrados, y trabaja en una sola transacción.
- **Bloqueos:** productos con `FOR UPDATE` en orden (ventas y devoluciones). En pagos y devoluciones se bloquea antes la venta. Así no hay stock negativo ni doble devolución con operaciones simultáneas.
- **Idempotencia:** `client_request_id` en ventas, pagos y devoluciones. La pantalla genera uno por formulario.
- **Datos históricos:** `sale_items` es inmutable para la app (precio y costo congelados). Los pagos se anulan con motivo, no se borran. Las devoluciones se agregan, no modifican la venta.
- **Lectura:** RLS (dueño o admin, usuario activo) en las tablas nuevas. La vista `sales_overview` usa `security_invoker`, así aplica la RLS de quien consulta. El público no tiene acceso.
- **Detalle:** `DOCUMENTACION_VENTAS.md`, `DOCUMENTACION_PAGOS.md`, `DOCUMENTACION_INVENTARIO_VENTAS.md`.

## 5 octies. Reportes, rentabilidad y cierres (Fase 9)

- **Una sola fuente de verdad:** las funciones SQL `report_summary`, `report_series`, `report_products`, `report_expenses` y `report_sellers` calculan todo. Usan la base común `report_sales_base` y alimentan los informes, los paneles de inicio, la vista previa y el cierre.
- **Seguridad:**
  - Las funciones de informe son `SECURITY INVOKER`, así que la RLS aplica.
  - Además `report_scope` impide que un vendedor pida datos de otro (42501).
  - `report_sellers` es solo para el admin.
  - Nada es accesible para anon.
- **Cierres:**
  - `close_month` (v2) usa `closing_figures`, que es interna, y un bloqueo por vendedor.
  - `preview_month_closing` no guarda nada.
  - `rectify_month_closing` es solo admin: crea un cierre nuevo y conserva el original.
  - Inmutabilidad por trigger (`monthly_closings_immutable`) e índice único parcial de cierre normal.
- **Cobro posterior al cierre:**
  - `recalc_sale_paid` marca la transacción.
  - `guard_sales_update` acepta solo el cambio de `amount_paid` y `payment_status` en ventas de meses cerrados.
- **Fechas:** días de America/Guayaquil. Ventas, costo y devoluciones por `sale_date`; cobrado por `paid_at`; gastos por `expense_date`; inventario de cierre reconstruido con `inventory_movements`.
- **Frontend:**
  - Gráficos propios en SVG y CSS, sin librerías.
  - CSV en el navegador con los datos ya autorizados.
  - Impresión con `@media print`.
- **Detalle:** `DOCUMENTACION_FORMULAS_FINANCIERAS.md`, `DOCUMENTACION_REPORTES.md`, `DOCUMENTACION_CIERRES_MENSUALES.md`, `DOCUMENTACION_EXPORTACIONES.md`.

## 6. Comunicación frontend ↔ backend

1. El navegador carga la app estática desde Vercel.
2. `src/lib/supabase.js` crea un único cliente con `VITE_SUPABASE_URL` y `VITE_SUPABASE_ANON_KEY` (claves públicas por diseño).
3. Las páginas usan `src/services/*` (nunca Supabase directamente).
4. Visitantes: leen `catalog_products`, `catalog_product_images`, `public_seller_contacts` y `categories`.
5. Vendedores/admin: inician sesión con Supabase Auth (`AuthContext`, fase 3); cada consulta lleva su JWT y RLS filtra por `auth.uid()`. Detalle en `DOCUMENTACION_AUTENTICACION.md`.
6. Operaciones de varias tablas (ventas, inventario, cierres) se hacen con `supabase.rpc(...)`.
7. Imágenes: `supabase.storage.from('product-images')`.
8. La clave `service_role` **nunca** se usa en el frontend ni se sube al repositorio. Se usará solo en
   funciones de servidor (Edge Functions), por ejemplo para la IA comercial.

### Advertencia esperada en Supabase

El *Security Advisor* de Supabase marcará `catalog_products`, `catalog_product_images` y
`public_seller_contacts` como "Security Definer View". Es intencional: son la puerta pública al
catálogo y exponen solo columnas seguras, con o sin sesión.

## 7. ANNYS AI (Fase 10)

```
React (/panel/ia) ──functions.invoke + JWT──▶ Edge Function annys-ai (Deno, Supabase)
                                               │ 1. auth.getUser(token) + perfil activo
                                               │ 2. alcance desde el perfil (vendedor = él mismo)
                                               │ 3. report_* con el cliente DEL USUARIO (RLS)
                                               │ 4. ai_begin_request (clave secreta, cuotas)
                                               │ 5. OpenAI gpt-6-luna (OPENAI_API_KEY, secreto)
                                               │ 6. validar, ai_finish_request, ai_save_insights
                                               ▼
                                   ai_requests (consumo)  ai_insights (historial)
```

- La clave de OpenAI y la clave secreta de Supabase solo existen en la Edge Function.
- La IA interpreta cifras calculadas en SQL; no tiene herramientas ni acceso a la base.
- Alertas de inventario: SQL directo desde React (`report_products`), sin IA.
- Tablas nuevas: `ai_settings` (límites), `ai_requests` (consumo). `ai_insights` gana trazabilidad.
- Detalle: `DOCUMENTACION_ANNYS_AI.md`, `DOCUMENTACION_SEGURIDAD_IA.md`, `DOCUMENTACION_PROVEEDOR_IA.md`.

## 8. Entornos

| Entorno | Dónde | Variables |
|---|---|---|
| Local | `npm run dev` (http://localhost:5173) | `.env.local` (no se sube a Git) |
| Producción | Vercel | Variables configuradas en el panel de Vercel |
| Android | Capacitor (`webDir: dist`) | Las mismas de producción, incluidas en el build |

## 9. Versiones verificadas

React 19.3 · React Router 7.18 · Vite 8.4 · Lucide React 1.88 · @supabase/supabase-js 2.120 ·
PostgreSQL 17 (Supabase) · Node.js requerido: 20.19+ o 22.12+.
