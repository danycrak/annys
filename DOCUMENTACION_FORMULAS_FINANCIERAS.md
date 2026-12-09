# Fórmulas financieras de ANNYS (Fase 9)

Todas las cifras se calculan **en la base de datos**, con las funciones `report_*`. No hay copias de las fórmulas en el navegador.
Las mismas funciones alimentan los informes, los paneles de inicio, la vista previa del cierre y el cierre guardado.

Versión de fórmulas: **2**. Se guarda en el cierre como `snapshot.formula_version`.

## 1. Periodo y zona horaria

- Un periodo son días completos en **America/Guayaquil (UTC−5, sin horario de verano)**.
- `desde`–`hasta` significa `[desde 00:00, hasta + 1 día 00:00)` hora de Ecuador.
- Ejemplo: una venta del 31-dic 23:59 en Ecuador (que en UTC ya es 1-ene 04:59) cuenta en **diciembre**.
- Columnas `timestamptz` (`sale_date`, `paid_at`): se comparan con esos instantes.
- Columnas `date` (`expense_date`): se comparan por día.
- El periodo máximo de un informe es de 366 días.

## 2. Qué venta cuenta

| Estado de la venta | ¿Cuenta? | Ventas netas | Costo |
|---|---|---|---|
| `completed` | Sí | total − devoluciones parciales | Σ (cantidad − devuelta) × `unit_cost` |
| `returned` (devuelta completa) | Sí, con neto 0 | 0 | 0 |
| `cancelled` (anulada) | No; se informa aparte (`cancelled_count`) | — | — |

## 3. Fórmulas

| Métrica | Fórmula | Fecha que usa |
|---|---|---|
| Ventas brutas | Σ `sales.total` (ya con descuento) de las ventas que cuentan | `sale_date` |
| Devoluciones | Σ `sale_returns.returned_amount` de esas ventas, proporcional al descuento | `sale_date` de la **venta** |
| **Ventas netas** | brutas − devoluciones | `sale_date` |
| **Costo de ventas** | Σ (cantidad vendida − devuelta) × `sale_items.unit_cost` (costo **histórico**, guardado al vender) | `sale_date` |
| **Ganancia bruta** | ventas netas − costo de ventas | `sale_date` |
| Margen % | ganancia bruta ÷ ventas netas × 100 | — |
| **Gastos** | Σ `expenses.amount` | `expense_date` |
| **Resultado** | ganancia bruta − gastos | mixto, como arriba |
| Ticket promedio | ventas netas ÷ número de ventas completadas | `sale_date` |
| Pagos recibidos | Σ `sale_payments.amount` con `kind = payment`, no anulados | **`paid_at`** |
| Reembolsos | Σ `sale_payments.amount` con `kind = refund`, no anulados | **`paid_at`** |
| **Dinero cobrado** | pagos − reembolsos | **`paid_at`** |
| **Saldo pendiente del periodo** | Σ máx(neto − pagado, 0) de las ventas del periodo (pagado a hoy) | `sale_date` |
| Total por cobrar | Σ saldo de **todas** las ventas hasta el fin del periodo (a hoy) | `sale_date` ≤ fin |
| Valor de inventario (cierre) | Σ stock al **fin del mes** × `cost_price` vigente al cerrar | movimientos de inventario |

## 4. Reglas que evitan errores

1. **Ventas no es dinero cobrado.**
   - Un abono de diciembre a una venta de noviembre suma al cobrado de diciembre.
   - En cambio, la venta suma a las ventas de noviembre.
   - Pendiente y cobrado se muestran por separado.
2. **Sin doble conteo de inventario.**
   - Comprar mercadería para revender **no es gasto**: se registra como entrada de inventario.
   - Su costo entra en "costo de ventas" solo cuando se vende.
   - Por eso "Empaque e insumos" es solo para material de empaque u operación.
3. **Devoluciones.** Se restan del mes de la **venta**, no del mes en que se devuelve. Así cada mes muestra su rentabilidad real.
4. **Costo histórico.** La ganancia usa el `unit_cost` guardado en cada línea de venta. Si después cambias el costo del producto, las ventas pasadas no cambian.
5. **Por producto.**
   - El ingreso de cada línea es (importe − devuelto) × (total ÷ subtotal), para repartir el descuento.
   - La suma de los productos puede diferir de las ventas netas en algún centavo por redondeo.

## 5. Funciones SQL

| Función | Devuelve |
|---|---|
| `report_summary(desde, hasta, vendedor)` | Un JSON con todas las métricas de la tabla del punto 3 |
| `report_series(desde, hasta, vendedor, 'day'\|'month')` | Serie para gráficos |
| `report_products(desde, hasta, vendedor, categoría)` | Una fila por producto, incluidos los que no vendieron |
| `report_expenses(desde, hasta, vendedor)` | Gastos por categoría |
| `report_sellers(desde, hasta)` | Resumen de cada vendedor (solo admin) |
| `product_stock_at(producto, instante)` | Stock en un instante: stock actual − movimientos posteriores |
| `report_sales_base` | Base común de ventas netas y costo (interna, pero respeta la RLS) |

## 6. Limitaciones conocidas

- El costo de los productos no tiene historial. El valor del inventario del cierre usa el `cost_price` vigente el día del cierre, y queda congelado en ese valor.
- Los productos creados después del fin de un periodo no aparecen en "Sin ventas" de ese periodo, porque no existían.
- Las "Alertas de stock" de los informes usan el stock **actual**. El cierre guarda el stock a fin de mes.
