# Diagnóstico y propuesta · Fase 6 (productos, fotografías e inventario)

Fecha: 8-dic-2026. Etapas 1 y 2. **No se modificó código, base de datos, Storage ni políticas.**

## 1. Cómo se inspeccionó

- **Esquema de producción:** el que auditamos en la Fase 2 (`resultado_inspeccion.json`), más las migraciones aplicadas después.
- **Réplica local de tu base** (las 12 migraciones, Auth y API reales), con cuentas de prueba de los mismos roles. Probé los permisos con peticiones HTTP reales como anónimo y como Any. Los cambios de prueba se revirtieron.
- **Código:** `AuthContext`, servicios, páginas del panel (Fase 4), categorías (Fase 5) y documentación.

## 2. Esquema real que se usará

**`products`:**
- `id`, `seller_id` (FK a profiles), `category_id` (FK a categories, RESTRICT), `name` varchar(180), `description`
- `cost_price` ≥ 0, `sale_price` ≥ 0, `stock` ≥ 0, `minimum_stock` ≥ 0
- `active`, `featured`, `created_at`, `updated_at`
- **No hay columna SKU.**

**`product_images`:**
- `id`, `product_id` (FK, RESTRICT), `storage_path`, `is_primary`, `sort_order`, `created_at`
- Índices únicos: una sola foto principal por producto y ruta única.

**`inventory_movements`:**
- `id`, `product_id`, `seller_id`, `movement_type`, `quantity` > 0, `previous_stock` ≥ 0, `new_stock` ≥ 0, `description`, `reference_id`, `created_at`
- `movement_type` admite: entry, exit, adjustment, sale, return.
- Una restricción obliga a que la cuenta cuadre: nuevo = anterior ± cantidad.
- **No hay columna para el usuario responsable.**

**Storage:**
- Bucket `product-images`: público para lectura, máximo 5 MB, solo JPEG, PNG y WebP.
- Ruta obligatoria: `{seller_id}/{product_id}/archivo`.
- Las políticas de subir, cambiar y borrar exigen ser el dueño del producto o el admin.

**Funciones de la base (RPC):**
- `adjust_inventory(producto, tipo, cantidad, motivo)`: entry, exit y adjustment (este último recibe el stock contado).
- `create_sale` y `return_sale` mueven el stock en las ventas.
- Todas bloquean la fila del producto (`FOR UPDATE`) mientras trabajan.
- Un trigger registra el stock inicial como movimiento al crear el producto.

## 3. Qué ya existe y está comprobado

| Control | Comprobado en la réplica |
|---|---|
| Any crea un producto a nombre de Even | ❌ Rechazado por RLS |
| Any cambia el dueño (`seller_id`) de su producto | ❌ Sin permiso de columna |
| Any edita un producto de Even | Afecta 0 filas |
| Any mueve el inventario de Even | ❌ «No puedes mover el inventario de otro vendedor» |
| Editar `stock` directamente | ❌ Sin permiso: solo cambia por las funciones de inventario |
| Borrar movimientos o productos | ❌ Sin permiso (historial inmutable, no hay borrado físico) |
| Any ve los movimientos de Even | 0 filas |
| Salida mayor que el stock | ❌ «Stock insuficiente» |
| **Concurrencia:** 3 salidas simultáneas de 1 unidad con stock 2 | 2 aceptadas, 1 rechazada, stock final 0 (nunca negativo) |
| Costo visible para el público | ❌ «permission denied» |
| Catálogo público | Ya oculta los productos inactivos y agotados; usa vistas sin costo y sin stock exacto |

**En el panel (Fase 4)** ya existen:
- las listas de productos e inventario, solo de consulta;
- el selector de categorías activas (Fase 5);
- los componentes visuales (Modal, ConfirmDialog, DataTable, FormField y Toast).

**Falta en el panel:**
- formulario de alta y edición de productos;
- subida y gestión de fotos;
- operaciones de inventario y su historial por producto;
- activar y desactivar productos.

## 4. Problemas encontrados

| Id | Problema | Comprobado | Propuesta |
|---|---|---|---|
| **P6-01** | **El público puede leer el stock exacto** (y el `seller_id`) de todos los productos activos, incluidos los agotados, consultando la tabla `products` directamente. Es un permiso de columna antiguo para `anon`; el catálogo no lo usa. | Sí: la API devolvió `stock` sin iniciar sesión. | Quitar a `anon` el SELECT directo sobre `products` y `product_images`. El catálogo sigue funcionando con las vistas `catalog_*`. |
| **P6-02** | Los movimientos **no registran quién los hizo**. Si Daniel ajusta el producto de Any, queda como si fuera de Any. | Revisión del esquema | Nueva columna `inventory_movements.created_by`, que se llena sola con el usuario de la sesión en todos los caminos: ajustes, ventas, devoluciones y stock inicial. Los movimientos anteriores quedan como «no registrado». |
| **P6-03** | Se puede registrar una foto en tu producto que apunte al archivo de **otro vendedor**: la tabla no comprueba la ruta. | Sí: Any lo hizo con un archivo de Even (borré la fila). | Un trigger que exige que `storage_path` empiece por `{dueño}/{producto}/`. Además, máximo 8 fotos por producto. |
| **P6-04** | Cambiar la foto principal son dos pasos, y el índice único puede fallar a medias. | Revisión | Función `set_primary_product_image(foto)` que lo hace de una vez. |
| **P6-05** | Las salidas y correcciones pueden guardarse **sin motivo**. | Revisión | `adjust_inventory` exigirá motivo para salida y corrección. Las entradas siguen con motivo opcional. |
| **P6-06** | La base acepta un nombre de producto en blanco. | Revisión | Restricción: nombre de 2 a 150 caracteres sin espacios sobrantes; descripción hasta 2000. Se crea sin tocar los datos que ya tengas. Si algún producto existente no la cumple, se avisa y no se aplica a ese producto. |

**Sin cambios:**
- El bucket se queda **público para lectura**. Son las fotos del catálogo, no archivos privados. Las rutas llevan identificadores imposibles de adivinar, y subir, cambiar o borrar sigue protegido por dueño.
- Consecuencia: una foto de un producto desactivado seguiría abriéndose si alguien ya tiene su enlace exacto.
- No se guardan imágenes en Base64.

## 5. Propuesta de implementación

### Base de datos (una migración incremental, `20261208090000_productos_inventario_fase6.sql`)

- Corrige P6-01 a P6-06. No recrea tablas, no borra datos y no debilita ninguna política.
- Se entrega con un paquete para el SQL Editor y pruebas que se revierten solas, como en las fases 2 y 5.

### Operaciones de inventario en la interfaz (mismos tipos reales de la base)

| En pantalla | Tipo real | Motivo | Efecto |
|---|---|---|---|
| Stock inicial | entry (automático al crear) | — | Lo registra el trigger |
| Entrada de mercancía | entry | Opcional | Suma |
| Salida (merma, daño, uso) = ajuste negativo | exit | **Obligatorio** | Resta; nunca por debajo de 0 |
| Corrección por conteo (ajuste + o −) | adjustment | **Obligatorio** | Fija el stock contado y guarda la diferencia |
| Salida por venta / devolución | sale / return | Automático | Llegan con el módulo de ventas (Fase 7) |

- Una corrección nunca edita un movimiento: siempre crea uno nuevo que compensa.
- **Indicadores de stock:**
  - Agotado: stock = 0.
  - Stock bajo: stock ≤ mínimo.
  - Normal: el resto.

### Fotos

**Antes de subir**, el navegador valida:
- el tipo (JPG, PNG o WebP, también por contenido);
- el tamaño (5 MB como máximo).

**La subida:**
- reduce la foto a 1600 px como máximo y la convierte a WebP para que cargue rápido;
- guarda en `{vendedor}/{producto}/{uuid}.webp`.

**Gestión:**
- vista previa, foto principal, reordenar con botones ↑ ↓ y eliminar con confirmación (se borran el archivo y su fila);
- si falla el registro, se borra el archivo subido para no dejar huérfanos.

### Archivos

| Archivo | Cambio |
|---|---|
| `src/services/productsService.js` (nuevo) | `createProduct` (el `seller_id` sale de la sesión; solo el admin elige otro vendedor), `updateProduct`, `setProductActive`, `getProductForEdit` |
| `src/services/productImagesService.js` (nuevo) | Validar, comprimir, subir, registrar, elegir principal, reordenar, eliminar |
| `src/services/inventoryService.js` (nuevo) | `moverInventario` (llama a la RPC), `listProductMovements`; mueve aquí `listInventoryMovements` |
| `src/pages/panel/ProductsPage.jsx` | Botón «Nuevo producto», orden (nombre, precio, stock, recientes), filtro de stock, acciones Editar / Inventario / Activar-Desactivar |
| `src/pages/panel/ProductEditorPage.jsx` (nuevo) | Rutas `/panel/productos/nuevo` y `/panel/productos/:id`: datos, fotos e inventario con historial |
| `src/pages/panel/InventoryPage.jsx` | Historial global (admin) o propio, con responsable y motivo; botón de movimiento |
| Componentes nuevos en `src/components/products/` | `ProductForm`, `ProductImageUploader`, `ProductGalleryEditor`, `InventoryBadge`, `InventoryAdjustmentModal`, `InventoryHistory`, `ProductFilters`, `StockAlert` |
| `src/routes/*`, `navegacion.js` | Rutas nuevas protegidas (vendedor y admin) |

Se reutilizan los de la Fase 4 y 5:
- `ProductCard` y `ProductGallery` del catálogo;
- `CategorySelect`, `DataTable`, `Modal`, `ConfirmDialog` y `Toast`.

### Pruebas (etapa 5)

**En la réplica:**
- SQL de permisos e integridad (incluida la concurrencia).
- Navegador y API con Daniel, Any, Even y público: todo lo que pide la sección 11 del prompt.
- Regresión de las fases 3, 4 y 5.

**En producción:**
- Una lista corta para tus cuentas.
- Ojo: un producto de prueba no se puede borrar si tiene movimientos, solo desactivar. Por eso sugiero crear productos reales.

## 6. Decisiones que tomo salvo que digas otra cosa

- **SKU:** el modelo no lo tiene y el prompt lo pide «si el modelo lo contempla». No lo agrego. Si lo quieres, es una columna opcional que se puede sumar después sin romper nada.
- **Sin borrado físico de productos**, ni siquiera de los nuevos sin historia: se desactivan. Así se mantiene el permiso actual (nadie tiene DELETE).
- **El admin puede crear productos a nombre de cualquier vendedor** (Daniel administra todo). Una vendedora, solo a su nombre.
