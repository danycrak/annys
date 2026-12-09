# Productos · Fase 6

## Qué puede hacer cada quien

| Acción | Any / Even (vendedoras) | Daniel (admin) |
|---|---|---|
| Ver productos en el panel | Solo los suyos | Todos (filtro por vendedor) |
| Crear producto | A su nombre (no puede elegir otro dueño) | Para cualquier vendedor activo |
| Editar nombre, descripción, categoría, precio, costo, mínimo, publicado, destacado | Solo los suyos | Todos |
| Cambiar el dueño de un producto | No | No (nadie: no hay permiso de columna) |
| Editar el stock a mano | No: solo con movimientos de inventario | No: solo con movimientos |
| Borrar un producto | No existe: se **desactiva** | No existe: se desactiva |

La seguridad real está en la base (RLS y permisos de columna), no en la pantalla: las pruebas H02 a H05
lo comprueban haciendo peticiones directas a la API.

## Pantallas

- **`/panel/productos`** · lista con foto, nombre, categoría, (vendedor para el admin), precio, costo, stock con
  indicador, estado y acciones **Editar**, **Inventario** y **Activar/Desactivar** (con confirmación).
  - Búsqueda por nombre, filtros por estado (activos, inactivos, stock bajo, agotados), categoría y vendedor,
    y orden (nombre, más recientes, precio, menos stock). Todo queda en la dirección: se puede recargar o compartir.
  - Aviso de stock (`StockAlert`) con botones «Ver agotados» y «Ver stock bajo».
- **`/panel/productos/nuevo`** · formulario. Al crear, lleva a la ficha del producto para agregar fotos.
- **`/panel/productos/:id`** · ficha con tres secciones: **Datos**, **Fotos** e **Inventario** (stock, botón
  «Registrar movimiento» e historial). Si el producto no existe o es de otra persona: «Producto no encontrado».

## Campos y validaciones

| Campo | Columna | Regla (pantalla y base) |
|---|---|---|
| Nombre | `name` | 2 a 150 caracteres, sin espacios sobrantes (se limpian al guardar) |
| Descripción | `description` | Opcional, máximo 2000 caracteres. La ve el público |
| Categoría | `category_id` | Solo categorías activas (trigger de la Fase 5) |
| Precio de venta | `sale_price` | Mayor que 0 en pantalla; ≥ 0 en la base. Lo ve el público |
| Costo | `cost_price` | ≥ 0. **Privado**: solo la dueña y el admin |
| Stock inicial | `stock` (solo al crear) | Entero ≥ 0. Queda como movimiento de entrada en el historial |
| Stock mínimo | `minimum_stock` | Entero ≥ 0. Con esa cantidad o menos se marca «Stock bajo» |
| Publicado | `active` | Si está desactivado no aparece en la tienda |
| Destacado | `featured` | Aparece en «Destacados» de la portada |

El formulario muestra la ganancia por unidad y avisa si el precio es menor que el costo.
No hay SKU (decisión aprobada en el diagnóstico).

## Qué ve el público

Solo las vistas `catalog_products` y `catalog_product_images`: nombre, descripción, precio, categoría,
si hay stock (sí/no), foto principal y WhatsApp del vendedor. **Nunca** el costo, el margen ni el stock exacto:
desde la Fase 6 el público no tiene permiso de lectura sobre `products` ni `product_images` (P6-01).
Los productos inactivos o agotados no se muestran.

## Archivos

- Servicios: `src/services/productsService.js`, `src/services/productImagesService.js`, `src/services/inventoryService.js`.
- Componentes (`src/components/products/`): `ProductForm`, `ProductList`, `ProductCard` (tarjeta compacta del
  panel; la pública sigue en `components/catalog/ProductCard`), `ProductFilters`, `ProductGallery`,
  `ProductImageUploader`, `InventoryBadge`, `InventoryAdjustmentModal`, `InventoryHistory`, `StockAlert`.
- Páginas: `src/pages/panel/ProductsPage.jsx`, `src/pages/panel/ProductEditorPage.jsx` (incluye `NewProductPage`),
  `src/pages/panel/InventoryPage.jsx`.
- Opciones de filtros y orden: `src/utils/productos.js`.
- `useDatos` admite `{ conservar: true }` para no desmontar la ficha mientras se recarga tras subir fotos.
