# REQUERIMIENTOS.md · Requerimientos de ANNYS

## 1. Actores

| Actor | Descripción |
|---|---|
| Cliente | Visitante sin cuenta que consulta el catálogo y contacta por WhatsApp. |
| Vendedor | Any (bolsos, mochilas, carteras y accesorios) y Even (joyería y accesorios). Administra solo su información. |
| Administrador general | Daniel. Vende tecnología y además supervisa y gestiona toda la plataforma. |

## 2. Requerimientos funcionales

### Catálogo público
- **RF-01** Mostrar el catálogo de productos activos sin necesidad de registrarse.
- **RF-02** Filtrar productos por categoría y por vendedor; buscar por nombre.
- **RF-03** Ver el detalle de un producto: imágenes, descripción, precio de venta, disponibilidad, categoría y vendedor.
- **RF-04** Botón "Consultar por WhatsApp" que abre el chat del vendedor del producto con un mensaje prellenado.
- **RF-05** El contacto por WhatsApp **no** registra una venta ni modifica el inventario.
- **RF-06** Los productos sin existencias se muestran como "Agotado" (o se ocultan, según configuración).

### Autenticación y roles
- **RF-07** Inicio de sesión para vendedores y administrador con Supabase Auth.
- **RF-08** Roles `admin` y `vendedor` (`seller` en la base); el rol determina las pantallas y los datos accesibles.
- **RF-09** El administrador puede crear, activar o desactivar vendedores.

### Productos y categorías
- **RF-10** Cada producto pertenece a exactamente un vendedor.
- **RF-11** El vendedor crea, edita, activa/desactiva y elimina sus propios productos. *(Fase 2: en la base real "eliminar" = desactivar; borrar no está permitido para no perder el historial de ventas y movimientos.)*
- **RF-12** Subir una o varias imágenes por producto (Supabase Storage).
- **RF-13** Registrar el costo de adquisición como dato privado.
- **RF-14** Categorías dinámicas administradas por el admin. Iniciales: Tecnología, Bolsos y accesorios, Joyería.
- **RF-15** Cada vendedor tiene un número de WhatsApp asociado que usan sus productos.

### Inventario
- **RF-16** Controlar las existencias de cada producto.
- **RF-17** Registrar entradas, salidas y ajustes de inventario con motivo y fecha.
- **RF-18** Alertar productos con existencias bajas.

### Ventas y gastos
- **RF-19** Registrar ventas **manualmente** cuando se concreta la operación (fecha, productos, cantidades, precio, cliente opcional, método de pago).
- **RF-20** Al registrar una venta se descuenta el inventario automáticamente.
- **RF-21** Anular una venta y devolver las existencias.
- **RF-22** Registrar gastos del vendedor (concepto, monto, fecha).

### Reportes
- **RF-23** Reportes por vendedor: ventas, ganancia (precio − costo), gastos, utilidad, productos más vendidos e inventario valorizado.
- **RF-24** Filtros por rango de fechas.
- **RF-25** El administrador ve reportes consolidados de toda la plataforma y por vendedor.

### Futuro
- **RF-26** Módulo de inteligencia artificial comercial (recomendaciones de reposición, precios y descripciones).
- **RF-27** Versión Android con Capacitor.

## 3. Requerimientos no funcionales

### Seguridad y privacidad
- **RNF-01** Una única base de datos PostgreSQL centralizada; la separación entre vendedores se aplica con RLS.
- **RNF-02** Todas las tablas con RLS activado; sin políticas abiertas por defecto.
- **RNF-03** Costos, ventas, gastos y reportes nunca son accesibles al público ni a otros vendedores (sí al admin).
- **RNF-04** En el frontend solo se usa la clave pública `anon`; la `service_role` nunca se expone.
- **RNF-05** Variables de entorno fuera del repositorio (`.env.local` en `.gitignore`).
- **RNF-06** Validación de datos en el frontend y restricciones en la base de datos (precios ≥ 0, stock ≥ 0).

### Usabilidad y diseño
- **RNF-07** Diseño responsive (mobile first) para celulares, tabletas y computadoras.
- **RNF-08** Identidad visual según BRAND.md.
- **RNF-09** Accesibilidad: contraste mínimo 4.5:1 en textos, foco visible, etiquetas en formularios, textos alternativos.
- **RNF-10** Interfaz en español; precios en dólares (USD) con formato `es-EC`.

### Rendimiento
- **RNF-11** Carga inicial ligera: imágenes optimizadas (WebP, carga diferida) y paginación del catálogo.
- **RNF-12** Fuentes auto-alojadas y solo con los subconjuntos necesarios.

### Mantenibilidad y escalabilidad
- **RNF-13** Código modular según ARQUITECTURA.md; acceso a datos solo desde `services/`.
- **RNF-14** Agregar vendedores o categorías no requiere cambios de código.
- **RNF-15** Control de versiones con Git y GitHub; commits pequeños y descriptivos.
- **RNF-16** Documentación actualizada en cada fase (AVANCE.md).

### Disponibilidad y despliegue
- **RNF-17** Publicación en Vercel con HTTPS.
- **RNF-18** Compatibilidad con Capacitor para empaquetar la app Android sin reescribir la interfaz.

## 4. Cobertura en la base de datos (Fase 2, estructura real)

| Requerimiento | Cómo lo cumple la base |
|---|---|
| RF-01, RF-03, RF-06 | Vista `catalog_products` (activos, `in_stock`, foto principal, vendedor) y `catalog_product_images` |
| RF-02 | Filtros por `category_id` y `seller_id` sobre `catalog_products` |
| RF-04, RF-15 | `profiles.whatsapp_number`, expuesto en `catalog_products.seller_whatsapp` y `public_seller_contacts` (pendiente: cargar los números, P17) |
| RF-05 | Ninguna consulta pública escribe datos; las ventas solo nacen de `create_sale()` con sesión |
| RF-07–RF-09 | Perfil automático seller inactivo; el admin activa y cambia roles; nadie más puede (trigger) |
| RF-10, RF-11, RF-13 | `products.seller_id` fijo, RLS por dueño, `cost_price` sin permiso público |
| RF-12 | Bucket `product-images` y tabla `product_images` (una foto principal) |
| RF-14 | Tabla `categories`; solo el admin la gestiona; 3 iniciales en `seed.sql` |
| RF-16–RF-18 | `adjust_inventory()`, `inventory_movements`, `minimum_stock` |
| RF-19–RF-21 | `create_sale()` (transaccional e idempotente) y `return_sale()` |
| RF-22 | Tabla `expenses` por vendedor |
| RF-23–RF-25 | Datos históricos en `sale_items` (precio y costo congelados) y `close_month()`; los reportes se construyen en fases posteriores |
| RNF-01–RNF-03 | RLS en las 11 tablas, permisos por columna y política restrictiva de usuario activo; verificado con `supabase/tests/01_pruebas_fase2.sql` |
| RNF-06 | Restricciones CHECK (precios, stock, totales, movimientos que cuadran) |

## 5. Cobertura de la Fase 3 (autenticación)

| Requerimiento | Implementación |
|---|---|
| RF-07 Inicio de sesión | `/login` con `signInWithPassword`; recuperación (`/recuperar-password`, `/restablecer-password`) y cierre de sesión |
| RF-08 Roles | Rol leído de `profiles`; `/admin` solo admin, `/seller` vendedor y admin, `ProtectedRoute` + RLS |
| RF-09 Activar/desactivar vendedores | Backend listo (solo un admin cambia `role`/`active`); el panel muestra el equipo y su estado. La pantalla para activar/desactivar llega en el módulo de usuarios |
| RF-15 WhatsApp del vendedor | Cada usuario lo edita en `/perfil` (solo dígitos, validado también en la base, P3-01) |
| RNF-03 / RNF-04 | Rutas privadas protegidas; solo clave anon en el frontend; errores sin datos sensibles |

## 6. Cobertura de la Fase 4 (interfaz)

| Requerimiento | Implementación |
|---|---|
| RF-01 Catálogo sin registro | `/` y `/catalogo` leen las vistas públicas; sin sesión |
| RF-02 Filtros y búsqueda | Búsqueda por nombre, categoría, vendedor y orden (novedades, precio) en `/catalogo` |
| RF-03 Detalle | `/producto/:id`: galería, descripción, precio, disponibilidad, categoría y vendedor |
| RF-04 / RF-05 WhatsApp | Mensaje con producto, precio y enlace al número del vendedor; no registra ventas |
| RF-06 Agotados | Decisión de la Fase 4: se **ocultan** (no aparecen en listas; su enlace muestra "no disponible") |
| Paneles por rol | Resumen admin con comparación por vendedor; panel de vendedor con avisos; módulos de consulta |
| RNF-07 Responsive | 2/3/4 columnas, tablas como tarjetas, barra inferior en el panel, probado a 360 y 390 px |
| RNF-08 / RNF-09 | Identidad de `BRAND.md`, foco visible, etiquetas, `aria-*`, teclado (Esc, flechas) |
| RNF-03 | El costo, los gastos y las ganancias solo aparecen en el panel (RLS); ninguna respuesta pública los incluye |

Pendiente para la fase funcional: formularios de productos y fotos, registro de ventas, gastos, ajustes de
inventario, cierre mensual y activación de vendedores.

## 7. Cobertura de la Fase 5 (categorías dinámicas)

| Requerimiento | Implementación |
|---|---|
| Categorías administrables | `/admin/categorias`: crear, editar, activar y desactivar (solo admin; RLS) |
| Sin categorías fijas en el código | Menú, portada, filtros y selector leen la tabla `categories` |
| Validaciones | Nombre obligatorio (2–60), sin duplicados (sin distinguir mayúsculas ni espacios, en la base); aviso si solo cambian tildes; descripción ≤ 300; icono con formato. Las mismas reglas en el formulario y en la base |
| Vendedoras | Solo leen las activas (más las inactivas de sus productos); no pueden crear, editar, borrar ni cambiar el estado |
| Público | Solo ve las activas; una categoría inactiva muestra «Categoría no disponible» |
| Integridad | Desactivación lógica; sin borrado físico; productos, ventas y movimientos intactos; productos nuevos no pueden usar una categoría inactiva |
| Integración con productos | `CategorySelect` (solo activas; conserva la inactiva actual marcada), listo para la Fase 6 |

## 8. Cobertura de la Fase 6 (productos, fotos e inventario)

| Requerimiento | Cómo se cumple | Prueba |
|---|---|---|
| Vendedoras gestionan sus productos | Formulario y ficha; RLS limita a lo propio | S08, S20, H02 |
| Dueño tomado de la sesión, no modificable | `createProduct` con el usuario; RLS + permiso de columna | H03, H04 |
| Admin administra todos | Selector de vendedor al crear; RLS de admin | A01–A08 |
| Activar/desactivar, sin borrado físico | Confirmación; no hay permiso DELETE | S29–S31 |
| Inventario transaccional, sin negativos | `adjust_inventory` con `FOR UPDATE` | S23, S36, H07 |
| Movimiento con responsable y motivo | `created_by` + motivo obligatorio en salida/corrección | S09, S24, S27, A06 |
| Historial de solo lectura | Sin UPDATE/DELETE; correcciones compensatorias | H08 |
| Indicadores de stock | `InventoryBadge`, `StockAlert` | S02 |
| Fotos en Storage, sin Base64 | Ruta obligatoria, 5 MB, JPG/PNG/WebP, máximo 8 | S11–S19, H09–H14 |
| Costo y stock exacto privados | Público solo en vistas `catalog_*` | H15, H16, S31 |
| Responsive | Lista, ficha y ventana en 390 px | M01–M04 |

## 9. Cobertura de la Fase 7 (catálogo público y WhatsApp)

| Requerimiento | Cómo se cumple | Prueba |
|---|---|---|
| Catálogo sin registro | Vistas públicas; rutas `/`, `/catalogo`, `/producto/:id` | P01–P03 |
| Búsqueda por nombre y descripción | Filtro `or` con texto escapado | P05–P07 |
| Filtros (categoría, vendedor, disponibilidad, precio), orden y limpiar | `FilterBar`, estado en la URL | P08–P17 |
| Paginación | 24 por página, «Ver más productos» | P18 |
| Detalle con galería, vendedor y relacionados | `ProductDetailPage` | D01–D07 |
| Agotado nunca presentado como disponible | Insignia «Agotado», schema.org OutOfStock | P10, D08, D09 |
| Inactivos no accesibles | Filtro en la vista | P11, D10, S11, S12 |
| WhatsApp del vendedor correcto, formato Ecuador, sin enlaces rotos | `normalizarWhatsApp`, número desde la vista | D03, W01–W06, V01–V04 |
| Mensaje automático con datos reales | `mensajeProducto` | D04 |
| Consulta ≠ venta | Abrir WhatsApp no escribe en la base | W03 |
| Sin costos, correos ni claves en el navegador | Vistas sin esas columnas; revisión de respuestas de red | S01–S13 |
| Vendedores: información pública limitada | `public_seller_contacts` con quienes venden | P01, S09, S10 |
| SEO y vista previa al compartir | `useMetadatos`, schema.org, `robots.txt`, `middleware.js` | D05, D06, simulación M01–M12 |
| Responsive (celular primero) | Filtros plegables, 390 px sin desbordes | M01–M03 |

## 10. Cobertura de la Fase 8 (ventas, pagos e inventario)

| Requerimiento | Cómo se cumple | Prueba |
|---|---|---|
| Venta asignada al usuario con sesión, solo productos propios | `create_sale` valida dueño; la pantalla no envía vendedor | B01, B06, B07, B22, V02, V29, V34, H01, H02 |
| Cantidades > 0, stock suficiente, productos activos, importes válidos | Validación en pantalla y en `create_sale` | B08–B13, V03–V06, V21 |
| Precio y costo históricos | `sale_items` congelado e inmutable | B02, B14, B16, H04 |
| Descuento de stock atómico con movimientos | Una transacción; movimientos `sale` | B03, B10, V09, D18 |
| Sin condiciones de carrera ni stock negativo | `FOR UPDATE` ordenado; CHECK de stock | Concurrencia 1 y 2, V21 |
| Envíos duplicados | `client_request_id` | B05, C03, D06, V08 |
| Pagos parciales, abonos, saldo, sin sobrepagos | `sale_payments`, `register_payment`, `sales_overview.balance` | C01–C12, V11–V15, V20, V33 |
| Historial de pagos con fecha, referencia y trazabilidad | Pagos no se borran; anulación con motivo | B04, C08–C10, V13, V14, D19 |
| Historial de ventas por vendedor, fecha y estado; búsqueda | `/panel/ventas` | V22–V26, V28, V30, V31 |
| Anulaciones y devoluciones parciales sin borrar historial | `sale_returns`, movimientos `return`, reembolsos | D01–D17, V16–V19 |
| Separación entre vendedores y sin datos al público | RLS, permisos y vista con `security_invoker` | B18, B19, C06, D09, F01, F02, V27, H05–H08 |
| Informes y cierre con devoluciones | `close_month` y `getResumenMes` con total neto | E01, E02 |
| Responsive | Formulario y detalle en 375 px | V37, V38 |

## 11. Cobertura de la Fase 9 (reportes, rentabilidad y cierres)

| Requerimiento | Cómo se cumple | Prueba |
|---|---|---|
| Panel del admin consolidado y por vendedor; periodos Hoy, 7 y 30 días, mes actual, mes anterior y rango | `/panel/informes`, `PeriodFilter`, `report_summary` | B06, B07, R01–R03, R09, A01–A03 |
| Paneles de vendedor solo con sus datos | `report_scope` + RLS | B01–B05, H01, H03, E01–E03 |
| Ventas netas (sin devoluciones ni anuladas) | `report_sales_base` | C01, C02 |
| Dinero cobrado por fecha real de pago | `sale_payments.paid_at` | C05, E08, C10, C11 |
| Saldo pendiente separado del cobrado | `pending_period`, `pending_total` | C06, R03 |
| Costo histórico, ganancia bruta, resultado, sin doble conteo | `unit_cost`; las compras de stock no son gasto | C03, C04, C07 |
| Análisis de productos (7 vistas) con filtros | `report_products` + `/panel/informes/productos` | C08, R11–R15, A06 |
| Comparativa de vendedores (admin) | `report_sellers` + `/admin/informes/vendedores` | B03, B07, A04, A05, R16, H02 |
| Cierre individual con resúmenes general, comercial, gastos, inventario y resultado | `close_month` v2, snapshot v2, `ClosingSummary` | E02–E04, C01–C04 |
| Cierre inmutable, sin duplicados, rectificación que conserva el original | Trigger, índice único parcial, `rectify_month_closing` | E05, E09–E14, A07–A09, C13, concurrencia |
| Límites de periodo en America/Guayaquil (fin de mes, cambio de año, medianoche) | `[desde 00:00, hasta+1 00:00)` −05:00 | D01–D04 |
| CSV con permisos e informe imprimible o PDF | `utils/csv.js`, `@media print` | R07, R08, R15, A05, C06 |
| Gráficos con datos reales y estado vacío | `BarChart`, `HBarChart` | R04, R06, R10 |
| Registro de gastos (solo meses abiertos) con categorías oficiales | `ExpenseForm`, `expenses_category_check`, guardia de mes cerrado | G01–G06, C09, E06 |
| Responsive | Informes y productos a 390 px | E04, E05 |

## 12. Cobertura de la Fase 10 (ANNYS AI)

| Requerimiento | Cómo se cumple | Prueba |
|---|---|---|
| Análisis de productos, ventas y rentabilidad con recomendaciones | Edge Function `annys-ai` + `report_*` de la Fase 9 | T01–T03, U05–U08 |
| Daniel consolidado; Any y Even solo lo suyo | alcance desde el perfil, RLS y `report_scope` | T01–T04, U18, U19, B01, B02 |
| Sin claves de IA en React ni en `VITE_` | secreto `OPENAI_API_KEY` en Edge Functions | T06a, T06b |
| Sin `service_role` en el frontend | clave secreta solo dentro de la función | A04, S01b |
| No confiar en el vendedor enviado por el navegador | se ignora para vendedores | T04, U18 |
| Límites de uso y control de consumo | `ai_settings`, `ai_requests`, `ai_begin_request` | T08a–f, B13–B15 |
| Datos personales mínimos | sin clientes, teléfonos ni notas; `store: false` | S03, S05 |
| La IA no recalcula cifras | cifras de SQL al lado del texto y verificación de números | T07a–c, U06 |
| Historial en `ai_insights` (leer, descartar) | `HistorialIA`, permisos solo de `is_read`/`is_dismissed` | T09a–d, U13–U15, C01–C03 |
| Interfaz: resumen, recomendaciones, destacados, alertas, chat, historial, fecha de generación | `/panel/ia` | U01–U22, T11 |
| Errores claros (sin datos, proveedor caído, sin cuota) | mensajes por código | T10a–d, U16, U17 |
