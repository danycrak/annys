# services/

Capa de acceso a datos. Los componentes y páginas **nunca** llaman a Supabase directamente:
lo hacen a través de funciones de esta carpeta, que usan el cliente de `@/lib/supabase.js`.

| Archivo | Uso |
|---|---|
| `categoriesService.js` | Listar categorías (todas para el admin; solo activas para el catálogo) |
| `catalogService.js` | Catálogo público: búsqueda, filtros, orden y detalle (vistas `catalog_products`, `catalog_product_images`, `public_seller_contacts`). Agotados solo con «Incluir agotados» (Fase 7) |
| `diagnosticsService.js` | Comprobaciones de la página `/diagnostico` |
| `authService.js` | Inicio y cierre de sesión, recuperación y cambio de contraseña |
| `profileService.js` | Perfil propio (leer y editar datos permitidos) |
| `panelService.js` | Lecturas del panel (Fase 4): productos con costo, inventario, gastos, cierres, equipo, resumen del mes por vendedor (desde la Fase 9 sale de `report_summary`/`report_sellers`) y actividad reciente |
| `reportsService.js` | Informes y cierres (Fase 9): `report_summary`, `report_series`, `report_products`, `report_expenses`, `report_sellers`, vistas de productos, lista y detalle de cierres, vista previa, cerrar mes y rectificar |
| `expensesService.js` | Gastos (Fase 9): categorías oficiales, validación, crear, editar y eliminar (la base bloquea meses cerrados) |
| `aiService.js` | ANNYS AI (Fase 10): análisis y chat por la Edge Function `annys-ai` (nunca con claves en el navegador), uso del día, historial (`ai_insights`) y alertas de inventario calculadas por SQL |
| `salesService.js` | Ventas (Fase 8): historial (`sales_overview`), detalle, productos vendibles, registrar venta, abonos, anular abono, devoluciones y anulación (todo por funciones `rpc`) |

Las operaciones que tocan varias tablas usan `supabase.rpc(...)`: `create_sale`, `register_payment`, `void_payment`, `return_sale_items`, `cancel_sale`, `adjust_inventory`, `close_month`, `preview_month_closing`, `rectify_month_closing` y las funciones de informe `report_*`.
