# ERD · Modelo de datos REAL de ANNYS

Base de datos única (PostgreSQL 17 en Supabase). Refleja la estructura de producción
inspeccionada el 7-dic-2026 **más** las correcciones de la Fase 2 (marcadas con ★).
Todos los identificadores principales son UUID. Los estados son columnas de texto con
`CHECK` (no enums). Todas las claves foráneas son `ON DELETE RESTRICT`.

> El diagrama se ve como gráfico en GitHub y en VS Code (extensión "Markdown Preview Mermaid
> Support"). No pude renderizarlo aquí para comprobarlo visualmente.

```mermaid
erDiagram
  AUTH_USERS ||--|| PROFILES : "1 a 1 (trigger on_auth_user_created)"
  PROFILES ||--o{ PRODUCTS : "vende"
  CATEGORIES |o--o{ PRODUCTS : "clasifica"
  PRODUCTS ||--o{ PRODUCT_IMAGES : "tiene fotos"
  PRODUCTS ||--o{ INVENTORY_MOVEMENTS : "historial de stock"
  PROFILES ||--o{ INVENTORY_MOVEMENTS : "dueño"
  PROFILES ||--o{ SALES : "registra"
  SALES ||--|{ SALE_ITEMS : "detalle"
  PRODUCTS ||--o{ SALE_ITEMS : "vendido en"
  SALES |o--o{ INVENTORY_MOVEMENTS : "reference_id (lógica)"
  PROFILES ||--o{ EXPENSES : "gasta"
  PROFILES ||--o{ MONTHLY_CLOSINGS : "cierra (seller_id, closed_by)"
  PROFILES |o--o{ AI_INSIGHTS : "recibe"
  PROFILES |o--o{ AUDIT_LOGS : "realiza"

  PROFILES {
    uuid id PK "= auth.users.id"
    varchar full_name
    varchar email UK
    varchar phone
    varchar whatsapp_number
    varchar role "admin | seller"
    boolean active "★ nace en false"
    timestamptz created_at
    timestamptz updated_at "★ trigger"
  }
  CATEGORIES {
    uuid id PK
    varchar name UK "único sin mayúsculas"
    text description
    varchar icon
    boolean active
    timestamptz created_at
    timestamptz updated_at "★ trigger"
  }
  PRODUCTS {
    uuid id PK
    uuid seller_id FK
    uuid category_id FK "opcional"
    varchar name
    text description
    numeric cost_price "privado"
    numeric sale_price
    int stock ">= 0, ★ solo por funciones"
    int minimum_stock
    boolean active
    boolean featured
    timestamptz created_at
    timestamptz updated_at "★ trigger"
  }
  PRODUCT_IMAGES {
    uuid id PK
    uuid product_id FK
    text storage_path "★ único"
    boolean is_primary "★ una por producto"
    int sort_order
    timestamptz created_at
  }
  INVENTORY_MOVEMENTS {
    uuid id PK
    uuid product_id FK
    uuid seller_id FK
    varchar movement_type "entry|exit|adjustment|sale|return"
    int quantity "> 0"
    int previous_stock
    int new_stock "★ debe cuadrar"
    text description
    uuid reference_id "venta"
    timestamptz created_at
  }
  SALES {
    uuid id PK
    text sale_number "★ V-000001"
    uuid client_request_id "★ idempotencia"
    uuid seller_id FK
    timestamptz sale_date
    varchar customer_name
    varchar customer_phone
    numeric subtotal
    numeric discount
    numeric total "= subtotal - discount"
    numeric amount_paid "★ <= total"
    varchar payment_status "pending|partial|paid"
    varchar payment_method
    varchar sale_status "completed|cancelled|returned"
    text notes
    timestamptz created_at
    timestamptz updated_at "★ trigger"
  }
  SALE_ITEMS {
    uuid id PK
    uuid sale_id FK
    uuid product_id FK
    varchar product_name "copia histórica"
    int quantity
    numeric unit_price "copia histórica"
    numeric unit_cost "copia histórica"
    numeric line_total "= quantity * unit_price"
    timestamptz created_at
  }
  EXPENSES {
    uuid id PK
    uuid seller_id FK
    varchar description
    varchar expense_category
    numeric amount "> 0"
    date expense_date
    varchar payment_method
    text receipt_path
    text notes
    timestamptz created_at
    timestamptz updated_at "★ trigger"
  }
  MONTHLY_CLOSINGS {
    uuid id PK
    uuid seller_id FK
    date period_start
    date period_end
    numeric total_sales
    numeric total_cost
    numeric gross_profit
    numeric total_expenses
    numeric net_profit
    numeric amount_collected
    numeric amount_pending
    numeric inventory_value
    jsonb snapshot
    timestamptz closed_at
    uuid closed_by FK
  }
  AI_INSIGHTS {
    uuid id PK
    uuid seller_id FK "null = general"
    varchar insight_type
    varchar title
    text description
    varchar priority "low|normal|high|critical"
    jsonb data_reference
    timestamptz generated_at
    timestamptz expires_at
    boolean is_read
    boolean is_dismissed
  }
  AUDIT_LOGS {
    uuid id PK
    uuid user_id FK
    varchar action "insert|update|delete"
    varchar entity_type "tabla"
    uuid entity_id
    jsonb old_data
    jsonb new_data
    inet ip_address
    timestamptz created_at
  }
```

## Relaciones y reglas de integridad

- `profiles.id` = `auth.users.id`. ★ Al crear un usuario en Auth se crea su perfil como
  `seller` **inactivo**; el admin lo activa. Nadie que no sea admin puede cambiar `role`,
  `active` o `email`, y siempre queda al menos un admin activo.
- ★ Usuario inactivo = sin acceso: `current_user_role()` devuelve null y una política
  restrictiva bloquea productos, ventas, gastos, cierres, movimientos, imágenes e IA.
- Un producto pertenece a un vendedor (`seller_id`) que no se puede cambiar desde la app.
- ★ `stock` solo cambia con `adjust_inventory()`, `create_sale()` y `return_sale()`, y cada
  cambio deja un `inventory_movements` (también el stock inicial al crear el producto).
- ★ Ventas y detalle solo nacen de `create_sale()`, que en una transacción bloquea los productos,
  valida dueño, estado y stock, copia nombre, precio y costo, descuenta stock y registra
  movimientos. En `sales` solo se editan cliente, teléfono, método, notas y monto pagado;
  `payment_status` se recalcula solo.
- ★ Un mes cerrado (`monthly_closings`) bloquea ventas, devoluciones y gastos con fecha en ese
  periodo (zona `America/Guayaquil`).
- ★ `audit_logs` se llena por triggers en perfiles, categorías, productos, imágenes, ventas,
  gastos y cierres. Nadie la edita ni borra desde la app; solo el admin la lee.
- No hay `DELETE` para la app en productos, ventas, detalle, movimientos, cierres ni bitácora:
  el historial no se pierde.

## Restricciones principales

| Tabla | Regla |
|---|---|
| products | precios y stock ≥ 0 |
| inventory_movements | quantity > 0; stocks ≥ 0; ★ `new_stock = previous_stock ± quantity` según el tipo |
| sales | `discount ≤ subtotal`; `total = subtotal − discount`; ★ `amount_paid ≤ total`; ★ `(seller_id, client_request_id)` único |
| sale_items | `line_total = quantity × unit_price` |
| monthly_closings | `period_end ≥ period_start`; `(seller_id, period_start, period_end)` único |
| product_images | ★ una principal por producto; ★ `storage_path` único |
| categories | nombre único sin distinguir mayúsculas |

## Vistas (lectura pública, con o sin sesión)

| Vista | Contenido |
|---|---|
| ★ `catalog_products` | Productos activos de vendedores activos y categorías activas: nombre, descripción, precio, destacado, `in_stock` (sí/no), categoría, vendedor, WhatsApp, foto principal. Sin costo ni stock exacto |
| ★ `catalog_product_images` | Fotos de los productos del catálogo |
| `public_seller_contacts` | `id`, `full_name`, `whatsapp_number` de perfiles activos; ★ incluye al admin. Solo SELECT |

## Funciones

| Función | Quién | Para qué |
|---|---|---|
| `current_user_role()`, `is_admin()` | todos | Rol del usuario (★ solo si está activo) |
| ★ `is_active_user()` | todos | ¿Usuario con perfil activo? |
| ★ `create_sale(...)` | vendedor / admin | Venta completa en una transacción, idempotente |
| ★ `return_sale(sale_id, motivo, estado)` | dueño / admin | Devolución o anulación; repone stock |
| ★ `adjust_inventory(producto, tipo, cantidad, descripción)` | dueño / admin | Entrada, salida o ajuste por conteo |
| ★ `close_month(año, mes, vendedor)` | vendedor (propio) / admin | Cierre de un mes terminado |
| ★ `is_period_closed(vendedor, fecha)` | autenticados | ¿Fecha en mes cerrado? |
| ★ `can_manage_product_image(ruta)` | autenticados | Permiso sobre archivos de Storage |
