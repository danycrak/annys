# COMPONENTES.md · Componentes reutilizables (Fase 4)

Cada componente tiene su CSS al lado y usa solo los tokens de `src/styles/variables.css`.
Ninguno llama a Supabase: los datos llegan por props desde las páginas, que usan `src/services/`.

## `src/components/ui/` · genéricos
| Componente | Props principales | Notas |
|---|---|---|
| `Button` | `variante` (primario, secundario, contorno, fantasma, peligro, whatsapp), `tamano` (md, sm), `icono`, `to` (ruta interna), `href` (externo), `cargando`, `soloIcono`, `bloque` | 44 px táctil; `cargando` deshabilita y anuncia `aria-busy` |
| `FormField` | `etiqueta`, `ayuda`, `error`, `as` | Etiqueta, ayuda y error accesibles (Fase 1) |
| `Alert` | `tipo` (info, exito, aviso, error), `titulo`, `accion` | Movido desde `pages/auth/` para reutilizarlo |
| `Badge` | `tono` (neutro, marca, exito, aviso, error, info), `icono` | Estados en tablas y tarjetas |
| `States.jsx` | `EmptyState`, `ErrorState` (`onReintentar`), `LoadingState`, `Skeleton` | Los tres estados obligatorios de cada vista |
| `Modal` | `abierto`, `onCerrar`, `titulo`, `pie`, `ancho` | `<dialog>` nativo: Esc, clic fuera y foco gestionado |
| `ConfirmDialog` | `abierto`, `titulo`, `textoConfirmar`, `peligro`, `procesando`, `onConfirmar`, `onCancelar` | Para acciones importantes de las próximas fases |
| `Toast` | `useToast().avisar(texto, tono)` | Proveedor en `src/context/ToastContext.jsx`; se usa al copiar un enlace y al cerrar sesión |
| `DataTable` | `columnas` (`clave`, `titulo`, `render`, `alinear`, `principal`, `ocultarEnMovil`), `filas`, `vacio` | Tabla en escritorio (con desplazamiento horizontal si no cabe) y tarjetas apiladas en celular |
| `StatCard` | `icono`, `titulo`, `valor`, `nota`, `tono` | `valor` undefined = esqueleto de carga. Contenedor `.indicadores` |
| `PageHeader` | `titulo`, `descripcion`, `acciones` | Encabezado de las páginas del panel |
| `SearchBar` | `valorInicial`, `onBuscar`, `placeholder`, `tamano` | `role="search"`, botón para borrar |

## `src/components/catalog/` · públicos
| Componente | Uso |
|---|---|
| `ProductCard` | Foto 1:1 (o recuadro si falta o falla), categoría, nombre, vendedor, precio, "Disponible", WhatsApp. Toda la tarjeta enlaza al detalle |
| `ProductGrid` | Rejilla 2/3/4 columnas con esqueletos, error con reintento y estado vacío configurable |
| `CategoryCard` | Acceso a una categoría; icono según `categories.icon` o el nombre (`iconoCategoria.js`) |
| `FilterBar` | Chips de categoría, filtro por vendedor, orden y contador "Solo disponibles" |
| `ProductGallery` | Imagen grande y miniaturas; flechas del teclado |
| `WhatsAppButton` | Enlace al vendedor con mensaje (`whatsappMensaje.js`); sin número, muestra un aviso |

## `src/components/panel/` · privados
| Componente | Uso |
|---|---|
| `Sidebar` | Menú lateral agrupado por rol, usuario, cerrar sesión. Cajón en celular |
| `MobileNavbar` | Barra inferior: 4 accesos + Menú |
| `navegacion.js` | Única definición de los enlaces por rol (lateral y barra inferior) |
| `MonthPicker` | Mes con anterior/siguiente; no permite meses futuros |
| `SellerFilter` · `SelectFilter` | Filtros del panel (el de vendedor solo para el admin) |
| `ActivityList` · `LowStockList` · `QuickLinks` | Bloques de los resúmenes |
| `indicadores.js` | Tarjetas de indicadores a partir de `getResumenMes()` |

## Hooks
| Hook | Uso |
|---|---|
| `useDatos(cargar, deps, { conservar })` | Carga con `datos`, `error`, `cargando`, `recargar`; descarta respuestas viejas. `conservar` mantiene los datos al recargar la misma consulta |
| `useFiltrosPanel()` | Mes, vendedor y demás filtros del panel guardados en la URL |
| `useToast()` | Avisos breves |
| `useAuth()` | Sesión, perfil y rol (Fase 3) |

## Utilidades
`utils/fechas.js` (mes actual, límites del mes y formatos en hora de Ecuador), `utils/format.js` (USD es-EC),
`utils/whatsapp.js` (enlace `wa.me`), `routes/paths.js` (`PATHS`, `rutaProducto`, `rutaCatalogo`).

Todos se pueden ver con datos de ejemplo en `/guia-de-estilo`.

## Fase 5 · Categorías

| Componente | Dónde | Uso |
|---|---|---|
| `MenuCategorias` | `components/layout/` | Menú «Categorías» de la cabecera con las activas; se cierra con Esc, clic fuera o al navegar |
| `CategoryForm` | `components/categories/` | Crear/editar categoría en un `Modal`: nombre, descripción, icono; validación y errores por campo |
| `CategorySelect` | `components/categories/` | Selector de categoría para productos: solo activas; muestra la inactiva actual como «(inactiva)» |
| `CategoriasProvider` / `useCategorias()` | `context/`, `hooks/` | `{ activas, error, recargar }` compartido por la tienda |
| `CategoriesPage` | `pages/admin/` | «Gestión de categorías» (`/admin/categorias`) |

## Fase 6 · Productos, fotos e inventario (`components/products/`)

| Componente | Uso |
|---|---|
| `ProductForm` | Crear/editar: nombre, descripción, `CategorySelect`, precio, costo (con ganancia), stock inicial (solo al crear), mínimo, publicado, destacado; selector de vendedor solo para el admin al crear |
| `ProductList` | Tabla/tarjetas con foto, categoría, precio, costo, stock e indicador, estado y acciones Editar, Inventario, Activar/Desactivar |
| `ProductCard` | Celda compacta (miniatura + nombre enlazado) del panel |
| `ProductFilters` | Búsqueda, estado, categoría, orden y vendedor (admin) en la URL |
| `ProductGallery` | Fotos del producto: principal, flechas ↑ ↓, eliminar con confirmación |
| `ProductImageUploader` | Elegir o arrastrar fotos; valida tipo real y 5 MB, optimiza a WebP y muestra el estado de cada una |
| `InventoryBadge` | Agotado / Stock bajo / Stock normal |
| `InventoryAdjustmentModal` | Entrada, salida o corrección por conteo, con motivo y vista previa del stock |
| `InventoryHistory` | Historial de solo lectura con responsable y motivo |
| `StockAlert` | Aviso de productos agotados o con stock bajo, con accesos a esos filtros |

Páginas: `pages/panel/ProductEditorPage.jsx` (`NewProductPage` y la ficha), `ProductsPage`, `InventoryPage`.
Rutas nuevas en `routes/paths.js`: `nuevoProducto`, `editarProducto` y `rutaEditarProducto(id)`.

## Fase 7 · Catálogo público

| Pieza | Cambio |
|---|---|
| `catalog/FilterBar` | Vendedor, disponibilidad, precio (Desde/Hasta + Aplicar), orden por nombre, «Limpiar filtros»; plegable en celular («Filtros y orden (n)») |
| `catalog/ProductCard` | Descripción breve (2 líneas), «Disponible/Agotado», botón «Preguntar» si está agotado |
| `catalog/WhatsAppButton` | Número normalizado; «Este vendedor aún no tiene WhatsApp registrado» si no es válido; variante para agotados |
| `catalog/whatsappMensaje.js` | `mensajeProducto` con el formato pedido y `enlaceProducto(id)` |
| `utils/whatsapp.js` | `normalizarWhatsApp`, `formatearWhatsApp`, `crearEnlaceWhatsApp` |
| `hooks/useMetadatos.js` | Título, descripción, canónico, Open Graph y JSON-LD por página |
| `pages/HomePage` | Sección «Nuestros vendedores» |
| `middleware.js` (raíz) | Vista previa de productos para robots en Vercel |

## Fase 8 · Ventas (`components/sales/`)

| Componente | Uso |
|---|---|
| `SalesDashboard` | Página de ventas: indicadores del periodo, filtros e historial |
| `SalesFilters` | Desde/hasta, estado, vendedor (admin) y búsqueda; estado en la URL |
| `SalesTable` | Historial (tabla en escritorio, tarjetas en celular) con enlace al detalle |
| `PaymentStatusBadge` | Estado de pago o de venta, más «Devolución parcial» |
| `SaleForm` | Registrar venta: validaciones, confirmación, bloqueo al guardar, id de petición |
| `SaleProductSelector` | Buscar y agregar productos propios con stock; cantidades con límite de stock |
| `SaleSummary` | Subtotal, descuento, total, pagado y saldo (vista previa) |
| `SaleDetail` | Detalle con importes, costo, productos, pagos y devoluciones |
| `PaymentForm` | Registrar abono (no supera el saldo) |
| `SaleCancellationDialog` | Devolución parcial o anulación con motivo, vista previa de importe y reembolso |
| `Ventas.css` | Estilos del módulo |

Servicio: `services/salesService.js`. Páginas: `pages/panel/SalesPage.jsx`, `NewSalePage.jsx`, `SaleDetailPage.jsx`.
Rutas: `nuevaVenta`, `detalleVenta` y `rutaVenta(id)` en `routes/paths.js`.

## Fase 9 · Informes, cierres y gastos

| Componente | Uso |
|---|---|
| `reports/PeriodFilter` | Selector de periodo (Hoy, 7 y 30 días, mes actual, mes anterior, rango) guardado en la URL |
| `reports/ReportsNav` | Pestañas Resumen, Productos, Vendedores (admin) y Cierres; conserva los filtros |
| `reports/BarChart` | Barras agrupadas en SVG con leyenda, títulos emergentes, tabla alternativa y estado vacío |
| `reports/HBarChart` | Ranking en barras horizontales (HTML/CSS) |
| `reports/EstadoResultados` | Tabla brutas → devoluciones → netas → costo → ganancia → gastos → resultado |
| `reports/tarjetasInforme.js` | 7 indicadores a partir de `report_summary` |
| `closings/ClosingSummary` | Resumen de cierre o vista previa: general, comercial, gastos, inventario, productos y resultado |
| `closings/EstadoCierre` | Insignia Vigente, Rectificación o Sustituido |
| `expenses/ExpenseForm` | Alta y edición de gastos con validaciones y aviso "comprar mercadería no es gasto" |

Páginas:

- `pages/panel/ReportsPage.jsx` (resumen), `ProductReportPage.jsx`, `ClosingsPage.jsx`, `ClosingDetailPage.jsx`, `ExpensesPage.jsx` (con formulario).
- `pages/admin/SellersReportPage.jsx`.

Hook: `hooks/useFiltrosInforme.js`. Utilidades: `utils/periodos.js` y `utils/csv.js`.

## Fase 10 · ANNYS AI

| Componente | Uso |
|---|---|
| `ai/AnalisisIA` | Resumen de la IA, cifras de SQL al lado, recomendaciones con prioridad, productos destacados, fecha de generación y aviso de cifras no verificadas |
| `ai/AlertasInventario` | Productos bajo el mínimo o con 60+ días sin vender (SQL, sin IA) |
| `ai/ChatIA` | Preguntas con ejemplos; la conversación no se guarda |
| `ai/HistorialIA` | Historial de `ai_insights`: leído, descartar, recuperar, filtro por tipo |
| `ai/prioridad.js` | Texto y tono de la prioridad |
| `ai/AnnysAI.css` | Estilos del módulo |

Página: `pages/panel/AnnysAIPage.jsx` (`/panel/ia`, ruta `PATHS.annysAI`). Servicio: `services/aiService.js`.
