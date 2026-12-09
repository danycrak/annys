# AUDITORÍA · Fase 2 · Base de datos y backend de ANNYS

> **Estado del documento (7-dic-2026):** Etapas 1 a 6 completas.
> Las correcciones autorizadas (P01–P16, P18) están **preparadas y probadas en una copia local**.
> **Todavía no se han aplicado en producción**: lo haces tú con el paquete de la sección 8.

| Dato | Valor |
|---|---|
| Fecha de la inspección | 7 de diciembre de 2026 (resultado en `supabase/auditoria/resultado_inspeccion.json`) |
| Método | Consulta de solo lectura `supabase/auditoria/01_inspeccion_solo_lectura.sql` ejecutada por el equipo en el SQL Editor |
| PostgreSQL | 17.12 (Supabase) |
| Historial de migraciones de la CLI | No existe (la base se creó desde el SQL Editor) |

## 1. Resumen

La base existe y su diseño general es bueno: 11 tablas con RLS, claves foráneas con `ON DELETE RESTRICT`,
restricciones CHECK en importes y stock, permisos por columna que impiden que el público lea
`cost_price` y que un vendedor cambie su propio `role`. Las funciones `current_user_role()` e
`is_admin()` están bien escritas (`SECURITY DEFINER`, `search_path` vacío).

Lo que falta o hay que corregir se concentra en cinco puntos:

1. **No existe una operación de venta transaccional.** Hoy la app tendría que insertar venta,
   detalle y stock por separado, y **no puede registrar movimientos de inventario** (no tiene permiso).
2. **No existe el bucket `product-images`** ni sus políticas.
3. **No hay categorías** (la tabla está vacía).
4. **No hay ningún trigger**: `updated_at` nunca se actualiza, la auditoría no registra nada y los
   usuarios nuevos no reciben perfil automáticamente.
5. **Un usuario desactivado conserva su acceso** (las políticas no miran `active`).

Datos actuales: 3 usuarios en Auth y 3 perfiles enlazados (Daniel `admin`, Any y Even `seller`, todos
activos, **ninguno con WhatsApp registrado**). Todas las demás tablas están vacías, por lo que las
correcciones no ponen en riesgo datos de negocio.

## 2. Comprobaciones pedidas

| Punto | Resultado |
|---|---|
| 11 tablas existen | ✅ Sí |
| RLS habilitado en las 11 | ✅ Sí (ninguna con FORCE RLS; correcto en Supabase) |
| `profiles.id` → `auth.users.id` | ✅ `profiles_id_fkey`, `ON DELETE RESTRICT`. 3 usuarios, 0 sin perfil, 0 perfiles huérfanos |
| `current_user_role()` | ✅ `SECURITY DEFINER`, `search_path=''`, lee `profiles.role` del usuario de la sesión. ⚠️ No mira `active` |
| `is_admin()` | ✅ Usa `current_user_role()`. Devuelve `false` (no `NULL`) sin sesión. Que en el SQL Editor diera `false` es lo esperado: allí no hay sesión de usuario |
| EXECUTE de esas funciones | anon y authenticated. Aceptable: solo devuelven el rol propio (o nada) |
| Vendedor no puede cambiar su rol | ✅ `authenticated` solo puede actualizar `full_name`, `phone`, `whatsapp_number` de `profiles` |
| Público no lee `profiles` | ✅ `anon` no tiene permiso sobre `profiles` |
| Vista `public_seller_contacts` | ✅ Solo `id`, `full_name`, `whatsapp_number`. ⚠️ Excluye a Daniel (filtra `role = 'seller'`) aunque él también vende. ⚠️ Concede TRUNCATE/TRIGGER/REFERENCES además de SELECT |
| Público no lee costos | ✅ `anon` solo tiene SELECT por columna en `products`, sin `cost_price` |
| Público no lee ventas/gastos/cierres/movimientos | ✅ Sin permisos para `anon` |
| Bucket `product-images` | ❌ No existe (no hay ningún bucket) |
| Categorías iniciales | ❌ La tabla está vacía |
| Venta transaccional | ❌ No existe ninguna función |
| Triggers | ❌ Ninguno en `public` ni en `auth.users` |
| Integración React | ✅ `src/lib/supabase.js`, `.env.example` y `.gitignore` listos. Falta `.env.local` y ejecutar `npm install` |

## 3. Problemas detectados y solución propuesta

Importancia: 🔴 crítica · 🟠 alta · 🟡 media · 🟢 baja.
Ninguna solución borra tablas, columnas, filas, usuarios ni relaciones.

| # | Problema | Importancia | Solución propuesta | Tipo de cambio |
|---|---|---|---|---|
| P01 | No hay operación de venta transaccional: venta, detalle, stock y movimientos se harían por separado y podrían quedar a medias | 🔴 | Función `create_sale()` que hace todo en una transacción, bloquea los productos, impide stock negativo y copia precio y costo | Nueva función |
| P02 | La app no puede registrar movimientos de inventario (`authenticated` no tiene INSERT en `inventory_movements`) y el stock se puede cambiar directamente sin dejar historial | 🔴 | Funciones `adjust_inventory()` (entrada, salida, ajuste) y `return_sale()`; quitar el permiso de UPDATE directo sobre `products.stock` | Nuevas funciones + permiso por columna |
| P03 | Un vendedor puede insertar o editar `sale_items` y `sales` a mano: falsear costos históricos, totales o añadir productos de otro vendedor a su venta | 🟠 | Que ventas y detalle solo se creen con `create_sale()`. En `sales` dejar editar solo cliente, notas, método y monto pagado. Quitar INSERT/UPDATE directos en `sale_items` | Ajuste de permisos |
| P04 | Reintentos pueden duplicar ventas (no hay clave de idempotencia) y no hay número de venta legible | 🟠 | Añadir columnas `client_request_id` (único por vendedor) y `sale_number` (`V-000001`) a `sales` | 2 columnas nuevas (tabla vacía) |
| P05 | No existe el bucket `product-images` | 🟠 | Crearlo (público, 5 MB, JPEG/PNG/WebP) con políticas: subir/editar/borrar solo en `{seller_id}/{product_id}/…` del propio producto; admin todo | Bucket + 4 políticas |
| P06 | No hay categorías | 🟠 | Insertar Tecnología, Bolsos y accesorios, Joyería con `ON CONFLICT DO NOTHING` | Datos |
| P07 | Un usuario desactivado (`active = false`) conserva acceso a sus datos, y un admin desactivado sigue siendo admin | 🟠 | `current_user_role()` solo devuelve rol si el perfil está activo; añadir una política **restrictiva** "usuario activo" en las tablas privadas (se suma a las existentes, no las reemplaza) | Reemplazar 1 función + políticas nuevas |
| P08 | Sin sesión, el catálogo funciona; **con sesión**, un vendedor solo ve sus propios productos y fotos, así que no podría ver el catálogo completo | 🟡 | Vistas `catalog_products` y `catalog_product_images` (solo columnas públicas, productos activos de vendedores activos y categorías activas) para todos | 2 vistas nuevas |
| P09 | El público ve el stock exacto y productos de vendedores o categorías inactivos | 🟡 | La vista de catálogo muestra `in_stock` (sí/no) y filtra inactivos. Se mantienen los permisos actuales para no romper nada; se recomienda que la app use la vista | Vista nueva |
| P10 | `public_seller_contacts` no incluye a Daniel (admin que también vende) y concede permisos de más | 🟡 | Redefinir la vista con el mismo nombre y columnas, incluyendo vendedores activos con rol `seller` **o** `admin`; dejar solo SELECT | Reemplazar vista |
| P11 | No hay perfil automático para usuarios nuevos y `profiles.active` nace en `true` | 🟡 | Trigger en `auth.users` que crea el perfil como `seller` **inactivo**; cambiar el valor por defecto de `active` a `false` (no afecta a los 3 perfiles actuales) | Trigger + default |
| P12 | Ningún trigger mantiene `updated_at` | 🟢 | Trigger `set_updated_at` en las 5 tablas que tienen esa columna (profiles, categories, products, sales, expenses) | Triggers |
| P13 | `audit_logs` nunca se llena y el admin no puede leerla | 🟡 | Triggers de auditoría (perfiles, categorías, productos, ventas, gastos, cierres) y política de lectura solo para admin | Triggers + política |
| P14 | No hay función para el cierre mensual (nadie puede insertar en `monthly_closings`) | 🟡 | Función `close_month()` que guarda la fotografía del mes; bloquear ventas y gastos con fecha de un mes cerrado | Función + trigger |
| P15 | `inventory_movements` no valida que `new_stock` cuadre con `previous_stock ± quantity` | 🟢 | Añadir CHECK (la tabla está vacía) | Restricción nueva |
| P16 | `product_images`: varias fotos pueden ser "principal" y la misma ruta puede repetirse | 🟢 | Índice único parcial (una principal por producto) y `storage_path` único | 2 índices |
| P17 | Los perfiles no tienen WhatsApp, así que el botón de contacto no funcionaría | 🟡 | Lo completa el equipo (Daniel desde el panel o con un UPDATE que yo preparo) | Datos (lo decides tú) |
| P18 | Las 12 migraciones de `supabase/migrations/` **no corresponden** a la base real; un `db push` intentaría recrear todo | 🔴 | Mover esos archivos a `supabase/_archivo/diseno_inicial_no_aplicado/`; crear una migración "línea base" que documente la estructura real (marcada como ya aplicada) y, después, las migraciones incrementales | Solo archivos del repositorio |
| P19 | No consta si el registro público de usuarios está desactivado | 🟡 | Verificar en Authentication → Sign In / Providers que "Allow new users to sign up" esté apagado | Configuración (lo haces tú) |

### Lo que se conserva tal cual

Nombres de columnas actuales (`unit_price`, `unit_cost`, `line_total`, `sale_status`, `period_start`,
`period_end`, `snapshot`, `entity_type`, `old_data`, `new_data`, etc.), los valores de los CHECK
(`entry/exit/adjustment/sale/return`, `pending/partial/paid`, `completed/cancelled/returned`),
`current_user_role()` (solo se le añade la condición de perfil activo), `is_admin()`, las 17 políticas
existentes, los UUID y los tres perfiles con sus roles.

### Diferencias con el diseño inicial (se documentan, no se cambian)

| Diseño inicial | Estructura real |
|---|---|
| `sale_items.unit_sale_price / unit_cost_price / subtotal / total_cost` | `unit_price / unit_cost / line_total` (el costo total se calcula `quantity * unit_cost`) |
| `sales.payment_status` incluía `refunded` | Estado de pago `pending/partial/paid` + `sale_status` `completed/cancelled/returned` |
| `sales.sale_number` | No existe (se propone añadir, P04) |
| `monthly_closings.year / month / total_units_sold / pending_payments / closing_data` | `period_start / period_end / amount_collected / amount_pending / snapshot` (unidades vendidas irán en `snapshot`) |
| `expenses.category` | `expense_category`, más `payment_method` y `receipt_path` |
| `audit_logs.entity / details` | `entity_type / old_data / new_data / ip_address` |
| `ai_insights` básico | Añade `priority`, `generated_at`, `expires_at`, `is_read`, `is_dismissed` |
| Tipos `movement_type` `in/out` | `entry/exit` |
| Enums de PostgreSQL | Texto con CHECK (equivalente) |
| `categories.slug`, `sort_order` | No existen (no se añaden salvo que lo pidas) |

## 4. Estructura real

### Funciones

| Función | Tipo | `search_path` | EXECUTE | Comentario |
|---|---|---|---|---|
| `current_user_role()` | SQL, STABLE, SECURITY DEFINER | `''` | anon, authenticated | Devuelve `profiles.role` del usuario autenticado |
| `is_admin()` | SQL, STABLE, SECURITY DEFINER | `''` | anon, authenticated | `coalesce(current_user_role() = 'admin', false)` |
| `rls_auto_enable()` | Event trigger | `pg_catalog` | — | Función de Supabase que activa RLS en tablas nuevas de `public`. Se conserva |

### Vistas

| Vista | Definición | Permisos |
|---|---|---|
| `public_seller_contacts` | `id, full_name, whatsapp_number` de `profiles` con `active = true` y `role = 'seller'`; `security_barrier` | anon y authenticated: SELECT, REFERENCES, TRIGGER, TRUNCATE |

### Triggers

Ninguno en `public` ni en `auth.users`. (En `storage.objects` existe `protect_objects_delete`, propio de Supabase.)

### Storage

No hay buckets ni objetos.

### Políticas RLS (17)

| Tabla | Política | Operación | Rol | Condición |
|---|---|---|---|---|
| `ai_insights` | `ai_insights_owner_read` | SELECT | authenticated | `((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin())` |
| `ai_insights` | `ai_insights_owner_update` | UPDATE | authenticated | `((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin())` |
| `categories` | `categories_admin_manage` | ALL | authenticated | `is_admin()` |
| `categories` | `categories_authenticated_read` | SELECT | authenticated | `((active = true) OR is_admin())` |
| `categories` | `categories_public_read` | SELECT | anon | `(active = true)` |
| `expenses` | `expenses_owner_manage` | ALL | authenticated | `((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin())` |
| `inventory_movements` | `inventory_movements_owner_read` | SELECT | authenticated | `((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin())` |
| `monthly_closings` | `monthly_closings_owner_read` | SELECT | authenticated | `((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin())` |
| `product_images` | `product_images_authenticated_manage` | ALL | authenticated | `(EXISTS ( SELECT 1 FROM products p WHERE ((p.id = product_images.product_id) AND ((p.seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()))))` |
| `product_images` | `product_images_public_read` | SELECT | anon | `(EXISTS ( SELECT 1 FROM products p WHERE ((p.id = product_images.product_id) AND (p.active = true))))` |
| `products` | `products_authenticated_read` | SELECT | authenticated | `((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin())` |
| `products` | `products_owner_manage` | ALL | authenticated | `((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin())` |
| `products` | `products_public_catalog` | SELECT | anon | `(active = true)` |
| `profiles` | `profiles_authenticated_read` | SELECT | authenticated | `((id = ( SELECT auth.uid() AS uid)) OR is_admin())` |
| `profiles` | `profiles_owner_update` | UPDATE | authenticated | `((id = ( SELECT auth.uid() AS uid)) OR is_admin())` |
| `sale_items` | `sale_items_owner_manage` | ALL | authenticated | `(EXISTS ( SELECT 1 FROM sales s WHERE ((s.id = sale_items.sale_id) AND ((s.seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()))))` |
| `sales` | `sales_owner_manage` | ALL | authenticated | `((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin())` |

### Permisos (GRANT) para anon y authenticated

| Objeto | Rol | Permisos |
|---|---|---|
| `ai_insights` | authenticated | SELECT |
| `categories` | anon | SELECT |
| `categories` | authenticated | INSERT, SELECT, UPDATE |
| `expenses` | authenticated | DELETE, INSERT, SELECT, UPDATE |
| `inventory_movements` | authenticated | SELECT |
| `monthly_closings` | authenticated | SELECT |
| `product_images` | anon | SELECT |
| `product_images` | authenticated | DELETE, INSERT, SELECT, UPDATE |
| `products` | authenticated | INSERT, SELECT, UPDATE |
| `profiles` | authenticated | SELECT |
| `public_seller_contacts` | anon | REFERENCES, SELECT, TRIGGER, TRUNCATE |
| `public_seller_contacts` | authenticated | REFERENCES, SELECT, TRIGGER, TRUNCATE |
| `sale_items` | authenticated | INSERT, SELECT, UPDATE |
| `sales` | authenticated | INSERT, SELECT, UPDATE |

Permisos por columna:

- `ai_insights` · authenticated · UPDATE: `is_dismissed`, `is_read`
- `products` · anon · SELECT: `active`, `category_id`, `created_at`, `description`, `featured`, `id`, `name`, `sale_price`, `seller_id`, `stock`, `updated_at`
- `profiles` · authenticated · UPDATE: `full_name`, `phone`, `whatsapp_number`

### Tablas, columnas, restricciones e índices

### `ai_insights`

| Columna | Tipo | Obligatoria | Valor por defecto |
|---|---|---|---|
| `id` | uuid | sí | `gen_random_uuid()` |
| `seller_id` | uuid | no |  |
| `insight_type` | character varying(50) | sí |  |
| `title` | character varying(180) | sí |  |
| `description` | text | sí |  |
| `priority` | character varying(20) | sí | `'normal'::character varying` |
| `data_reference` | jsonb | sí | `'{}'::jsonb` |
| `generated_at` | timestamp with time zone | sí | `now()` |
| `expires_at` | timestamp with time zone | no |  |
| `is_read` | boolean | sí | `false` |
| `is_dismissed` | boolean | sí | `false` |

Restricciones:

- CHECK `ai_insights_priority_check`: `CHECK (((priority)::text = ANY ((ARRAY['low'::character varying, 'normal'::character varying, 'high'::character varying, 'critical'::character varying])::text[])))`
- FK `ai_insights_seller_id_fkey`: `FOREIGN KEY (seller_id) REFERENCES profiles(id) ON DELETE RESTRICT`
- PK `ai_insights_pkey`: `PRIMARY KEY (id)`

Índices: `ai_insights_generated_idx`, `ai_insights_seller_idx`

### `audit_logs`

| Columna | Tipo | Obligatoria | Valor por defecto |
|---|---|---|---|
| `id` | uuid | sí | `gen_random_uuid()` |
| `user_id` | uuid | no |  |
| `action` | character varying(100) | sí |  |
| `entity_type` | character varying(100) | sí |  |
| `entity_id` | uuid | no |  |
| `old_data` | jsonb | no |  |
| `new_data` | jsonb | no |  |
| `ip_address` | inet | no |  |
| `created_at` | timestamp with time zone | sí | `now()` |

Restricciones:

- FK `audit_logs_user_id_fkey`: `FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE RESTRICT`
- PK `audit_logs_pkey`: `PRIMARY KEY (id)`

Índices: `audit_logs_created_idx`, `audit_logs_entity_idx`, `audit_logs_user_idx`

### `categories`

| Columna | Tipo | Obligatoria | Valor por defecto |
|---|---|---|---|
| `id` | uuid | sí | `gen_random_uuid()` |
| `name` | character varying(100) | sí |  |
| `description` | text | no |  |
| `icon` | character varying(60) | no |  |
| `active` | boolean | sí | `true` |
| `created_at` | timestamp with time zone | sí | `now()` |
| `updated_at` | timestamp with time zone | sí | `now()` |

Restricciones:

- PK `categories_pkey`: `PRIMARY KEY (id)`

Índices: `categories_name_unique_idx`

### `expenses`

| Columna | Tipo | Obligatoria | Valor por defecto |
|---|---|---|---|
| `id` | uuid | sí | `gen_random_uuid()` |
| `seller_id` | uuid | sí |  |
| `description` | character varying(200) | sí |  |
| `expense_category` | character varying(100) | no |  |
| `amount` | numeric(12,2) | sí |  |
| `expense_date` | date | sí | `CURRENT_DATE` |
| `payment_method` | character varying(30) | no |  |
| `receipt_path` | text | no |  |
| `notes` | text | no |  |
| `created_at` | timestamp with time zone | sí | `now()` |
| `updated_at` | timestamp with time zone | sí | `now()` |

Restricciones:

- CHECK `expenses_amount_check`: `CHECK ((amount > (0)::numeric))`
- FK `expenses_seller_id_fkey`: `FOREIGN KEY (seller_id) REFERENCES profiles(id) ON DELETE RESTRICT`
- PK `expenses_pkey`: `PRIMARY KEY (id)`

Índices: `expenses_date_idx`, `expenses_seller_idx`

### `inventory_movements`

| Columna | Tipo | Obligatoria | Valor por defecto |
|---|---|---|---|
| `id` | uuid | sí | `gen_random_uuid()` |
| `product_id` | uuid | sí |  |
| `seller_id` | uuid | sí |  |
| `movement_type` | character varying(20) | sí |  |
| `quantity` | integer | sí |  |
| `previous_stock` | integer | sí |  |
| `new_stock` | integer | sí |  |
| `description` | text | no |  |
| `reference_id` | uuid | no |  |
| `created_at` | timestamp with time zone | sí | `now()` |

Restricciones:

- CHECK `inventory_movements_movement_type_check`: `CHECK (((movement_type)::text = ANY ((ARRAY['entry'::character varying, 'exit'::character varying, 'adjustment'::character varying, 'sale'::character varying, 'return'::character varying])::text[])))`
- CHECK `inventory_movements_new_stock_check`: `CHECK ((new_stock >= 0))`
- CHECK `inventory_movements_previous_stock_check`: `CHECK ((previous_stock >= 0))`
- CHECK `inventory_movements_quantity_check`: `CHECK ((quantity > 0))`
- FK `inventory_movements_product_id_fkey`: `FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE RESTRICT`
- FK `inventory_movements_seller_id_fkey`: `FOREIGN KEY (seller_id) REFERENCES profiles(id) ON DELETE RESTRICT`
- PK `inventory_movements_pkey`: `PRIMARY KEY (id)`

Índices: `inventory_created_idx`, `inventory_product_idx`, `inventory_seller_idx`

### `monthly_closings`

| Columna | Tipo | Obligatoria | Valor por defecto |
|---|---|---|---|
| `id` | uuid | sí | `gen_random_uuid()` |
| `seller_id` | uuid | sí |  |
| `period_start` | date | sí |  |
| `period_end` | date | sí |  |
| `total_sales` | numeric(12,2) | sí | `0` |
| `total_cost` | numeric(12,2) | sí | `0` |
| `gross_profit` | numeric(12,2) | sí | `0` |
| `total_expenses` | numeric(12,2) | sí | `0` |
| `net_profit` | numeric(12,2) | sí | `0` |
| `amount_collected` | numeric(12,2) | sí | `0` |
| `amount_pending` | numeric(12,2) | sí | `0` |
| `inventory_value` | numeric(12,2) | sí | `0` |
| `snapshot` | jsonb | sí | `'{}'::jsonb` |
| `closed_at` | timestamp with time zone | sí | `now()` |
| `closed_by` | uuid | no |  |

Restricciones:

- CHECK `monthly_closings_amount_collected_check`: `CHECK ((amount_collected >= (0)::numeric))`
- CHECK `monthly_closings_amount_pending_check`: `CHECK ((amount_pending >= (0)::numeric))`
- CHECK `monthly_closings_check`: `CHECK ((period_end >= period_start))`
- CHECK `monthly_closings_total_cost_check`: `CHECK ((total_cost >= (0)::numeric))`
- CHECK `monthly_closings_total_expenses_check`: `CHECK ((total_expenses >= (0)::numeric))`
- CHECK `monthly_closings_total_sales_check`: `CHECK ((total_sales >= (0)::numeric))`
- FK `monthly_closings_closed_by_fkey`: `FOREIGN KEY (closed_by) REFERENCES profiles(id) ON DELETE RESTRICT`
- FK `monthly_closings_seller_id_fkey`: `FOREIGN KEY (seller_id) REFERENCES profiles(id) ON DELETE RESTRICT`
- PK `monthly_closings_pkey`: `PRIMARY KEY (id)`

Índices: `monthly_closings_period_idx`, `monthly_closings_seller_period_idx`

### `product_images`

| Columna | Tipo | Obligatoria | Valor por defecto |
|---|---|---|---|
| `id` | uuid | sí | `gen_random_uuid()` |
| `product_id` | uuid | sí |  |
| `storage_path` | text | sí |  |
| `is_primary` | boolean | sí | `false` |
| `sort_order` | integer | sí | `0` |
| `created_at` | timestamp with time zone | sí | `now()` |

Restricciones:

- FK `product_images_product_id_fkey`: `FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE RESTRICT`
- PK `product_images_pkey`: `PRIMARY KEY (id)`

Índices: `product_images_product_idx`

### `products`

| Columna | Tipo | Obligatoria | Valor por defecto |
|---|---|---|---|
| `id` | uuid | sí | `gen_random_uuid()` |
| `seller_id` | uuid | sí |  |
| `category_id` | uuid | no |  |
| `name` | character varying(180) | sí |  |
| `description` | text | no |  |
| `cost_price` | numeric(12,2) | sí | `0` |
| `sale_price` | numeric(12,2) | sí |  |
| `stock` | integer | sí | `0` |
| `minimum_stock` | integer | sí | `1` |
| `active` | boolean | sí | `true` |
| `featured` | boolean | sí | `false` |
| `created_at` | timestamp with time zone | sí | `now()` |
| `updated_at` | timestamp with time zone | sí | `now()` |

Restricciones:

- CHECK `products_cost_price_check`: `CHECK ((cost_price >= (0)::numeric))`
- CHECK `products_minimum_stock_check`: `CHECK ((minimum_stock >= 0))`
- CHECK `products_sale_price_check`: `CHECK ((sale_price >= (0)::numeric))`
- CHECK `products_stock_check`: `CHECK ((stock >= 0))`
- FK `products_category_id_fkey`: `FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE RESTRICT`
- FK `products_seller_id_fkey`: `FOREIGN KEY (seller_id) REFERENCES profiles(id) ON DELETE RESTRICT`
- PK `products_pkey`: `PRIMARY KEY (id)`

Índices: `products_active_idx`, `products_category_idx`, `products_seller_idx`

### `profiles`

| Columna | Tipo | Obligatoria | Valor por defecto |
|---|---|---|---|
| `id` | uuid | sí |  |
| `full_name` | character varying(120) | sí |  |
| `email` | character varying(255) | sí |  |
| `phone` | character varying(30) | no |  |
| `whatsapp_number` | character varying(30) | no |  |
| `role` | character varying(20) | sí | `'seller'::character varying` |
| `active` | boolean | sí | `true` |
| `created_at` | timestamp with time zone | sí | `now()` |
| `updated_at` | timestamp with time zone | sí | `now()` |

Restricciones:

- CHECK `profiles_role_check`: `CHECK (((role)::text = ANY ((ARRAY['admin'::character varying, 'seller'::character varying])::text[])))`
- FK `profiles_id_fkey`: `FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE RESTRICT`
- PK `profiles_pkey`: `PRIMARY KEY (id)`
- UNIQUE `profiles_email_key`: `UNIQUE (email)`

Índices: `profiles_email_key`

### `sale_items`

| Columna | Tipo | Obligatoria | Valor por defecto |
|---|---|---|---|
| `id` | uuid | sí | `gen_random_uuid()` |
| `sale_id` | uuid | sí |  |
| `product_id` | uuid | sí |  |
| `product_name` | character varying(180) | sí |  |
| `quantity` | integer | sí |  |
| `unit_price` | numeric(12,2) | sí |  |
| `unit_cost` | numeric(12,2) | sí |  |
| `line_total` | numeric(12,2) | sí |  |
| `created_at` | timestamp with time zone | sí | `now()` |

Restricciones:

- CHECK `sale_items_check`: `CHECK ((line_total = ((quantity)::numeric * unit_price)))`
- CHECK `sale_items_line_total_check`: `CHECK ((line_total >= (0)::numeric))`
- CHECK `sale_items_quantity_check`: `CHECK ((quantity > 0))`
- CHECK `sale_items_unit_cost_check`: `CHECK ((unit_cost >= (0)::numeric))`
- CHECK `sale_items_unit_price_check`: `CHECK ((unit_price >= (0)::numeric))`
- FK `sale_items_product_id_fkey`: `FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE RESTRICT`
- FK `sale_items_sale_id_fkey`: `FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE RESTRICT`
- PK `sale_items_pkey`: `PRIMARY KEY (id)`

Índices: `sale_items_product_idx`, `sale_items_sale_idx`

### `sales`

| Columna | Tipo | Obligatoria | Valor por defecto |
|---|---|---|---|
| `id` | uuid | sí | `gen_random_uuid()` |
| `seller_id` | uuid | sí |  |
| `sale_date` | timestamp with time zone | sí | `now()` |
| `customer_name` | character varying(150) | no |  |
| `customer_phone` | character varying(30) | no |  |
| `subtotal` | numeric(12,2) | sí | `0` |
| `discount` | numeric(12,2) | sí | `0` |
| `total` | numeric(12,2) | sí | `0` |
| `amount_paid` | numeric(12,2) | sí | `0` |
| `payment_status` | character varying(20) | sí | `'pending'::character varying` |
| `payment_method` | character varying(30) | no |  |
| `sale_status` | character varying(20) | sí | `'completed'::character varying` |
| `notes` | text | no |  |
| `created_at` | timestamp with time zone | sí | `now()` |
| `updated_at` | timestamp with time zone | sí | `now()` |

Restricciones:

- CHECK `sales_amount_paid_check`: `CHECK ((amount_paid >= (0)::numeric))`
- CHECK `sales_check`: `CHECK ((discount <= subtotal))`
- CHECK `sales_check1`: `CHECK ((total = (subtotal - discount)))`
- CHECK `sales_discount_check`: `CHECK ((discount >= (0)::numeric))`
- CHECK `sales_payment_status_check`: `CHECK (((payment_status)::text = ANY ((ARRAY['pending'::character varying, 'partial'::character varying, 'paid'::character varying])::text[])))`
- CHECK `sales_sale_status_check`: `CHECK (((sale_status)::text = ANY ((ARRAY['completed'::character varying, 'cancelled'::character varying, 'returned'::character varying])::text[])))`
- CHECK `sales_subtotal_check`: `CHECK ((subtotal >= (0)::numeric))`
- CHECK `sales_total_check`: `CHECK ((total >= (0)::numeric))`
- FK `sales_seller_id_fkey`: `FOREIGN KEY (seller_id) REFERENCES profiles(id) ON DELETE RESTRICT`
- PK `sales_pkey`: `PRIMARY KEY (id)`

Índices: `sales_date_idx`, `sales_payment_status_idx`, `sales_seller_idx`

## 5. Correcciones (Etapa 4)

Autorizadas el 7-dic-2026 (P01–P16 y P18). Todas son migraciones incrementales e idempotentes:
no borran tablas, columnas, datos ni usuarios, no cambian roles ni contraseñas y no renombran nada.

| Migración | Resuelve | Qué hace | ¿Reemplaza algo existente? |
|---|---|---|---|
| `20261207090000_linea_base_estructura_existente` | P18 | Documenta la base real. **Ya aplicada en producción** | No (no se ejecuta allí) |
| `20261207100000_updated_at` | P12 | `set_updated_at()` + 5 triggers | No |
| `20261207100100_usuarios_activos_y_perfiles` | P07, P11 | `current_user_role()` exige perfil activo (misma firma y permisos; `is_admin()` depende de ella y sigue igual); `is_active_user()`; 8 políticas **restrictivas**; `profiles.active` por defecto `false`; `handle_new_user()` en `auth.users`; `protect_profile_fields()` | Sí, el cuerpo de `current_user_role()` (justificado en P07; dependencias: `is_admin()` y las 17 políticas, que siguen funcionando) |
| `20261207100200_ventas_idempotencia_y_numero` | P04 | `sales.sale_number`, `sales.client_request_id`, índices únicos, CHECK `amount_paid ≤ total` | No (2 columnas nuevas en tabla vacía) |
| `20261207100300_integridad_inventario_e_imagenes` | P02, P15, P16 | CHECK de cuadre de movimientos; una foto principal; `storage_path` único; UPDATE de `products` solo en columnas editables (sin `stock` ni `seller_id`); stock inicial registrado como entrada | Sí, el permiso UPDATE de tabla en `products` pasa a ser por columnas |
| `20261207100400_cierre_mensual` | P14 | `is_period_closed()`, `close_month()`, guardia de gastos en meses cerrados | No |
| `20261207100500_ventas_e_inventario_rpc` | P01, P02, P03 | `create_sale()`, `return_sale()`, `adjust_inventory()`; se retiran INSERT/UPDATE directos en `sales` y `sale_items`; UPDATE de `sales` solo en cliente, teléfono, método, notas y monto pagado; `payment_status` recalculado; meses cerrados bloqueados | Sí, permisos de `sales` y `sale_items` (P03) |
| `20261207100600_auditoria` | P13 | `audit_row_change()` en 7 tablas; política de lectura solo admin | No |
| `20261207100700_catalogo_publico` | P08, P09, P10 | `catalog_products`, `catalog_product_images`; `public_seller_contacts` con mismo nombre y columnas, ahora incluye al admin y solo concede SELECT | Sí, la definición y los permisos de `public_seller_contacts` (P10) |
| `20261207100800_storage_imagenes` | P05 | Bucket `product-images` (público, 5 MB, JPEG/PNG/WebP), `can_manage_product_image()`, 4 políticas en `storage.objects` | No |
| `seed.sql` paso A | P06 | Tecnología, Bolsos y accesorios, Joyería (solo si no existen) | No |

No se tocó: las 11 tablas y sus columnas, las 17 políticas originales, `is_admin()`, los 3
perfiles, las claves foráneas ni el trigger de eventos `rls_auto_enable`.

## 6. Pruebas (Etapa 5)

Script: `supabase/tests/01_pruebas_fase2.sql` (83 pruebas). Usa los perfiles reales de Daniel,
Any y Even, simula cada sesión con su JWT y **deshace todo** al terminar.

### Ejecutadas (copia local, 7-dic-2026)
Copia local = imagen oficial `supabase/postgres` 17.6 + línea base + los 3 perfiles con sus UUID
reales + `02_aplicar_correcciones_fase2.sql` (aplicado dos veces, sin errores ni duplicados).

| Prueba pedida | Pruebas del script | Resultado local |
|---|---|---|
| 1. Daniel ve todo | `01` (5) | ✅ |
| 2. Any ve solo sus datos | `02` (3) | ✅ |
| 3. Even ve solo sus datos | `03` (3) | ✅ |
| 4. Any no ve ventas de Even | `04` (4) | ✅ |
| 5. Even no ve productos privados de Any | `05` (4) | ✅ |
| 6. anon no ve datos financieros | `06` (3) | ✅ |
| 7. anon ve el catálogo | `07` (3) | ✅ |
| 8. anon consulta `public_seller_contacts` | `08` (3) | ✅ |
| 9. Ningún vendedor se hace admin | `09` (7) | ✅ |
| 10. No se vende más que el stock | `10` (8) | ✅ |
| 11. Ventas e inventario consistentes | `11` (11) | ✅ |
| 12. Historial intacto | `12` (6) | ✅ |
| Extra: estructura, cierre mensual, inactivos, usuario nuevo, imágenes y Storage | `A`, `B`, `C`, `D`, `E` | ✅ |
| **Total** | | **83 de 83** |

Además:
- **Control de las pruebas:** al reabrir a propósito el UPDATE de `stock` y quitar la política
  de usuario activo, 6 pruebas fallaron como debían.
- **API real:** 15 peticiones HTTP vía PostgREST con JWT de Any y Even y como anónimo (crear
  producto, venta, reintento idempotente, sobreventa, PATCH de stock, aislamiento, catálogo,
  contactos, `profiles`, `cost_price`, hacerse admin, devolución): **15 de 15**.
- Las pruebas no dejaron datos: después de ejecutarlas, 0 productos y 0 ventas.

### Ejecutadas en producción (7-dic-2026, por el equipo)
- Paquete de correcciones aplicado.
- `01_pruebas_fase2.sql`: **83 OK, 0 fallidas, 0 omitidas (de 83)**.
- `/diagnostico`: todo correcto.

### Pendientes (en producción) · estado inicial
| Pendiente | Quién |
|---|---|
| Aplicar `supabase/auditoria/02_aplicar_correcciones_fase2.sql` | Equipo (SQL Editor) |
| Ejecutar `supabase/tests/01_pruebas_fase2.sql` y confirmar `83 OK, 0 fallidas, 0 omitidas` | Equipo (SQL Editor) |
| Subir una imagen real al bucket (en local Storage se simuló con tablas mínimas) | Fase de productos |
| Abrir `/diagnostico` con `.env.local` | Equipo |

Si la prueba `D03` sale **omitida**, significa que el SQL Editor no permitió crear un usuario de
prueba en `auth.users`; el trigger existe igualmente (lo comprueba `A08`) y se verificará al crear
el próximo usuario real.

## 7. Riesgos que quedan

- El público sigue pudiendo leer columnas públicas de `products` directamente (incluido el stock
  exacto y productos de vendedores inactivos); se conservó para no romper nada. La app usa
  `catalog_products`. Si quieres cerrarlo, es una migración de una línea.
- Hasta cargar los WhatsApp (P17), el botón de contacto no tendrá número.
- Hasta apagar el registro público (P19), alguien podría crear una cuenta; nacería inactiva y sin acceso.
- `npx supabase db push` solo es seguro después del `migration repair` descrito en `supabase/README.md`.

## 8. Cómo aplicarlo

1. SQL Editor → pegar `supabase/auditoria/02_aplicar_correcciones_fase2.sql` → **Run**
   (resultado esperado: `categorias = 3`, `bucket_product_images = 1`).
2. SQL Editor → pegar `supabase/tests/01_pruebas_fase2.sql` → **Run**
   (resultado esperado: `RESUMEN: 83 OK, 0 fallidas, 0 omitidas (de 83)`).
3. P17 y P19 según `supabase/README.md`, sección 3.

## 9. Próximo paso

Que revises y confirmes que la Fase 2 está terminada. La Fase 3 no empieza hasta entonces.
