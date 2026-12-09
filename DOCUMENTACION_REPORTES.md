# Reportes y estadísticas (Fase 9)

## 1. Pantallas

| Ruta | Quién | Contenido |
|---|---|---|
| `/panel/informes` | Admin y vendedores | Resumen: 7 indicadores, gráfico diario o mensual (ventas netas, ganancia bruta, cobrado), estado de resultados, gastos por categoría, ticket promedio, descuentos, devueltas y anuladas. Exportar CSV, imprimir o PDF |
| `/panel/informes/productos` | Admin y vendedores | Más vendidos, más ingreso, más ganancia, baja rotación, sin ventas, stock bajo y agotados. Gráfico top 10, tabla y CSV |
| `/admin/informes/vendedores` | Solo admin | Comparativa por vendedor: barras de ventas netas y resultado, tabla y CSV |
| `/panel/cierres` | Admin y vendedores | Cerrar un mes (con vista previa) e historial de cierres |
| `/panel/cierres/:id` | Dueño o admin | Detalle imprimible del cierre; el admin puede rectificar |
| `/panel/gastos` | Admin y vendedores | Alta, edición y borrado de gastos de meses abiertos |
| `/admin` y `/seller` | Según rol | Paneles de inicio. Desde la Fase 9 sus cifras salen de `report_summary` |

## 2. Filtros

Todos los filtros se guardan en la URL, así que se pueden recargar y compartir.

- **Periodo:** Hoy, Últimos 7 días, Últimos 30 días, Mes actual (por defecto), Mes anterior y Rango personalizado (máximo 366 días; al mover una fecha, la otra se ajusta).
- **Vendedor:** solo el admin. "Todos" muestra el consolidado.
- **Categoría:** solo en productos.
- **Agrupación del gráfico:** por día hasta 62 días; por mes si el periodo es más largo.

## 3. Definiciones del análisis de productos

| Vista | Regla |
|---|---|
| Más vendidos | Unidades netas (menos devoluciones), de mayor a menor |
| Más ingreso | Ingreso neto con el descuento repartido |
| Más ganancia | Ingreso neto − costo histórico |
| Baja rotación | Activo, con stock, y vendido ÷ (vendido + stock) < 20 % |
| Sin ventas | Activo, sin ventas en el periodo (solo productos que ya existían al final del periodo) |
| Stock bajo | Activo, 0 < stock ≤ mínimo (stock **actual**) |
| Agotados | Activo, stock 0 (stock **actual**) |

## 4. Gráficos

Son componentes propios en SVG y CSS (`components/reports/BarChart.jsx` y `HBarChart.jsx`); no se añadió ninguna librería.

- Cada barra tiene un título emergente.
- Cada gráfico tiene la tabla "Ver los datos del gráfico", útil para lectores de pantalla.
- Hay estado vacío ("Sin ventas ni cobros en este periodo").
- Se imprimen con sus colores.

## 5. Seguridad

- Las funciones `report_*` son **SECURITY INVOKER**, así que la RLS de cada tabla sigue aplicando.
- Además validan el alcance con `report_scope`:
  - Un vendedor que pide los datos de otro recibe 42501.
  - `report_sellers` exige admin.
- `closing_figures` y `close_month_check` no se pueden ejecutar desde la app.
- El público (anon) no puede ejecutar ninguna función de informe.
- No se usa `service_role` en el navegador.

## 6. Rendimiento

- Los totales ya no dependen del límite de 1000 filas de la API: se calculan en SQL.
- Índices nuevos: `expenses(seller_id, expense_date)`, `sale_payments(seller_id, paid_at)` y `sales(seller_id, sale_date)`.
