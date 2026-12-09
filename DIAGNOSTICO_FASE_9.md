# Diagnóstico Fase 9: reportes, estadísticas, rentabilidad y cierres mensuales

Fecha: 8-dic-2026. Etapas 1 y 2 (diagnóstico y propuesta). **No se modificó código, tablas, funciones ni políticas.**
La inspección se hizo en la réplica local, que tiene el mismo esquema que producción con las Fases 2 a 8 aplicadas.

> Requisito previo: la Fase 9 se apoya en `sale_payments` y `sale_returns` (Fase 8).
> Antes de aplicar nada de esta fase en producción debe estar aplicado `supabase/auditoria/06_aplicar_fase8_ventas.sql`.

## 1. Lo que ya existe

### 1.1 Tabla `monthly_closings`

| Campo | Tipo | Nota |
|---|---|---|
| id, seller_id | uuid | |
| period_start, period_end | date | CHECK period_end ≥ period_start |
| total_sales, total_cost, gross_profit, total_expenses, net_profit | numeric | CHECK ≥ 0 en ventas, costo, gastos |
| amount_collected, amount_pending | numeric | CHECK ≥ 0 |
| inventory_value | numeric | |
| snapshot | jsonb | default `{}` |
| closed_at, closed_by | timestamptz, uuid | |

- Índice único `(seller_id, period_start, period_end)`.
- Trigger de auditoría.
- RLS: lee el dueño o el admin; exige usuario activo.
- Permisos: `authenticated` solo tiene SELECT. Se escribe únicamente con `close_month`.
- Filas: 0 en la réplica. En producción está por confirmar (consulta en §9).

### 1.2 Función `close_month(p_year, p_month, p_seller_id)`

- El admin puede cerrar a cualquier vendedor; el vendedor, solo a sí mismo.
- Solo cierra meses ya terminados (hora de Ecuador) y rechaza periodos solapados.
- Calcula ventas netas, costo histórico (`sale_items.unit_cost`) menos devoluciones parciales, gastos por `expense_date`, cobrado, pendiente y valor de inventario.
- Snapshot actual: generated_at, timezone, sales_count, cancelled_or_returned_count, units_sold, total_discount, top_products, expenses_by_category, products_low_stock.
- `is_period_closed(seller, fecha)` la usan los guardias de ventas, gastos e inventario.

### 1.3 Tabla `expenses`

| Campo | Nota |
|---|---|
| description, amount (>0), expense_date (date) | |
| expense_category | Texto libre. Valores vistos: Transporte, Marketing, Insumos |
| payment_method, receipt_path, notes | |

- Trigger `guard_expenses_closed_period` bloquea alta, cambio o borrado en meses cerrados.
- RLS: dueño o admin.
- No hay formulario de gastos en la app (la Fase 4 es solo lectura).

### 1.4 Datos de Fase 8 disponibles

- `sale_payments`: kind payment/refund, amount, **paid_at**, method, voided_at. Permite medir el dinero que entró en una fecha.
- `sale_returns` y `sale_return_items`: devoluciones y anulaciones con fecha `created_at` e importes.
- `sales_overview` (security_invoker): net_total, balance, returned_amount.
- `inventory_movements`: previous_stock, new_stock, created_at. Permite reconstruir el stock a una fecha.

### 1.5 Interfaz actual

| Página | Qué muestra hoy |
|---|---|
| `/panel/informes` (ReportsPage, Fase 4) | Estado de resultados de un mes calculado en el navegador con `getResumenMes`, y la lista de cierres. Muestra "El cierre mensual se hará desde una fase posterior". |
| AdminDashboard y SellerDashboard | Tarjetas del mes y actividad reciente. Sin periodos, gráficos ni comparativas. |
| `/panel/gastos` | Lista de gastos, solo lectura. |

No hay ninguna librería de gráficos en `package.json`. Como no se cambia el stack, los gráficos serían SVG y CSS propios.

## 2. Problemas encontrados

| Id | Gravedad | Problema |
|---|---|---|
| P9-01 | **Crítica** | `guard_sales_update` bloquea cualquier cambio en una venta de un mes cerrado. `register_payment` actualiza `sales.amount_paid`, así que **un saldo pendiente de un mes cerrado no se puede cobrar nunca**. Lo mismo pasa al anular un abono. |
| P9-02 | Alta | `close_month` calcula `amount_collected` como lo abonado acumulado a las ventas del mes. La definición pedida es dinero cobrado por fecha real de pago. Además el valor cambia según cuándo se cierre. |
| P9-03 | Alta | Inmutabilidad débil: solo depende de que no haya permisos de UPDATE o DELETE. Un admin con SQL o una función futura podría cambiar un cierre sin dejar rastro. |
| P9-04 | Alta | No existe rectificación. No hay columnas de tipo, motivo ni referencia al cierre original. El índice único impediría guardar una rectificación del mismo periodo. |
| P9-05 | Media | `inventory_value` usa el stock del momento del cierre, no el del último día del mes. Si se cierra el día 5, entran movimientos del mes siguiente. |
| P9-06 | Media | Al snapshot le faltan: productos agotados, productos registrados, unidades en stock, cobrado en el periodo, reembolsos, devoluciones del periodo, detalle por producto y versión de fórmulas. |
| P9-07 | Media | `expense_category` es texto libre. "Insumos" puede duplicar el costo si se registran como gasto compras de mercadería que ya entran como `cost_price`. |
| P9-08 | Media | Los informes se calculan en el navegador y PostgREST corta en 1000 filas. Con más datos los totales saldrían mal sin avisar. |
| P9-09 | Media | Las devoluciones posteriores al cierre del mes de la venta quedan bloqueadas por el mismo guardia. Se acepta como regla: la excepción se resuelve con rectificación (P9-04). |
| P9-10 | Baja | No hay exportación CSV, informe imprimible, gráficos, comparativa de vendedores ni análisis de productos. |
| P9-11 | Baja | No hay pantalla para cerrar el mes. Solo existe la función SQL. |

## 3. Fórmulas financieras propuestas

Montos en USD con 2 decimales.
Una venta "cuenta" si `sale_status` no es `cancelled`.
"Periodo" son días completos en America/Guayaquil: `[inicio 00:00, fin+1 00:00)`.

| Métrica | Fórmula | Fecha usada |
|---|---|---|
| Ventas brutas | Σ `sales.total` de ventas que cuentan | `sale_date` |
| Devoluciones | Σ `sale_return_items` (importe) de esas ventas | `sale_date` de la venta original (ver nota 1) |
| **Ventas netas** | ventas brutas − devoluciones | `sale_date` |
| **Costo de ventas** | Σ `sale_items.quantity × unit_cost` − Σ devuelto `× unit_cost` | `sale_date` |
| **Ganancia bruta** | ventas netas − costo de ventas | `sale_date` |
| **Gastos** | Σ `expenses.amount` | `expense_date` |
| **Resultado** | ganancia bruta − gastos | mixto (arriba) |
| Margen % | ganancia bruta / ventas netas | |
| **Dinero cobrado** | Σ pagos − Σ reembolsos de `sale_payments` no anulados | `paid_at` |
| **Saldo pendiente** | Σ `balance` de ventas que cuentan (neto − pagado) | Corte: ventas con `sale_date` ≤ fin del periodo, saldo calculado al momento del informe; en el cierre, saldo a fin de mes |
| Valor de inventario | Σ stock a fin del periodo × `cost_price` | stock reconstruido con `inventory_movements.new_stock` (último movimiento ≤ fin) |
| Ticket promedio | ventas netas / número de ventas que cuentan | `sale_date` |

**Nota 1.** La devolución se imputa al mes de la venta y no al mes de la devolución.
Así el mes muestra su rentabilidad real. Como un mes cerrado ya no admite devoluciones, los cierres no cambian.

**Nota 2.** No hay doble conteo de inventario.
Comprar mercadería no es un gasto: su costo entra en "costo de ventas" solo cuando se vende.
Por eso el gasto "Insumos" queda definido como material de empaque u operación, no mercadería para revender.
Se propone una lista fija de categorías de gasto (P9-07):

- Transporte
- Marketing
- Empaque e insumos
- Servicios
- Comisiones y tarifas
- Otros

**Nota 3.** "Dinero cobrado" y "ventas netas" son distintos a propósito.
Un abono de diciembre a una venta de noviembre suma al cobrado de diciembre, pero a las ventas de noviembre.

**Limitación documentada.** El valor de inventario usa el `cost_price` actual, porque el costo no tiene historial. En el cierre queda congelado con el valor de ese día.

## 4. Propuesta de base de datos

Una migración, `20261208160000_reportes_cierres_fase9.sql`, más el paquete `supabase/auditoria/07_aplicar_fase9_reportes.sql`.
Nada se borra ni se reconstruye, y ninguna política se debilita.

### P9-A. Cobros después del cierre (corrige P9-01)

- `guard_sales_update` permitirá en una venta de mes cerrado **solo** el cambio de `amount_paid` y `payment_status` cuando venga de `recalc_sale_paid`.
- Se reconoce con una variable de sesión local a la transacción que fija la propia función.
- El resto de campos sigue bloqueado.
- `register_payment` y `void_payment` exigirán que la fecha del abono (`paid_at`) esté en un mes **abierto** del vendedor.
- Efecto: el cierre de noviembre no cambia (ventas, costo, cobrado de noviembre). El abono cuenta en el cobrado de diciembre.

### P9-B. Cierre v2 (corrige P9-02, P9-05, P9-06)

- `close_month` mantiene su firma.
- `amount_collected` pasa a medir el cobrado por `paid_at` dentro del mes.
- `amount_pending` pasa a ser el saldo de las ventas del mes a fin de mes.
- `inventory_value` se calcula con el stock reconstruido a fin de mes.
- El snapshot añade `formula_version: 2` y estas secciones:
  - general
  - comercial: número de ventas, unidades, descuentos, devoluciones, reembolsos, ticket promedio
  - gastos por categoría
  - inventario: productos registrados, activos, unidades, agotados, stock bajo
  - detalle por producto: unidades, ventas, costo, ganancia
- `net_profit` y `gross_profit` no tienen CHECK, así que un mes con pérdida se puede cerrar. No se relaja ninguna restricción.
- `amount_collected` tiene CHECK ≥ 0. Por eso guardará los **pagos** del mes, y los reembolsos irán en `snapshot.refunds`. El cobrado neto que se muestra es pagos − reembolsos.

### P9-C. Inmutabilidad y rectificación (corrige P9-03, P9-04)

Columnas nuevas, todas con valor por defecto, así que no afectan las filas existentes:

| Columna | Valores |
|---|---|
| `closing_kind` | `normal` o `rectification` |
| `rectifies_id` | referencia al cierre que rectifica |
| `rectification_reason` | texto obligatorio, mínimo 10 caracteres, si es rectificación |
| `superseded_by` | rectificación vigente |

- El índice único actual se reemplaza por uno parcial: un solo cierre `normal` por vendedor y periodo. Las rectificaciones se encadenan.
- Trigger que **bloquea UPDATE y DELETE** en `monthly_closings`. Única excepción: marcar `superseded_by` desde la función de rectificación.
- RPC nueva `rectify_month_closing(p_closing_id, p_reason)`, **solo admin**. Recalcula con los datos actuales y crea una fila nueva de tipo `rectification`. El original queda intacto y se marca como sustituido. Queda en auditoría.
- La rectificación **no** reabre el mes; las operaciones siguen bloqueadas. Reabrir un mes no está en el alcance (se puede tratar en otra fase).

### P9-D. Funciones de informe en SQL (corrige P9-08)

Todas son `security invoker` con `search_path` fijo.
Validan identidad: un vendedor solo puede pedir sus datos; si pide otro `seller_id`, reciben error 42501.
El admin puede pedir todos o uno.

| Función | Devuelve |
|---|---|
| `report_summary(p_from date, p_to date, p_seller_id uuid)` | Una fila con todas las métricas de §3 |
| `report_series(p_from, p_to, p_seller_id, p_grain)` | Serie por día, semana o mes: ventas netas, ganancia, cobrado, gastos |
| `report_products(p_from, p_to, p_seller_id, p_category_id)` | Por producto: unidades, ingreso, costo, ganancia, stock, días sin venta |
| `report_sellers(p_from, p_to)` | Comparativa por vendedor, **solo admin** |
| `report_expenses(p_from, p_to, p_seller_id)` | Gastos por categoría |

- Rango máximo: 366 días.
- Fechas validadas (`p_from` ≤ `p_to`).

### P9-E. Categorías de gasto (corrige P9-07)

- CHECK con la lista de §3, añadido como `NOT VALID`.
- Las filas existentes se normalizan solo si la persona lo autoriza. El paquete muestra antes los valores distintos encontrados.
- Lo que no coincida pasa a "Otros", dejando el valor original en `notes`.

## 5. Propuesta de interfaz

Selector de periodo común: **Hoy · 7 días · 30 días · Mes actual · Mes anterior · Rango**.
Las fechas se calculan en hora de Ecuador.

| Pantalla | Contenido |
|---|---|
| `/panel/informes` (nueva versión) | Selector de periodo. Tarjetas: ventas netas, costo, ganancia bruta, gastos, resultado, cobrado, pendiente, margen. Gráfico de barras ventas/ganancia por día o mes. Gastos por categoría. Botones CSV e Imprimir. El admin tiene además un filtro de vendedor ("Todos" = consolidado). |
| `/panel/informes/productos` | Pestañas: más vendidos, más ingreso, más ganancia, baja rotación, sin ventas en el periodo, stock bajo, agotados. Filtros de vendedor (admin), categoría y periodo. |
| `/admin/informes/vendedores` | Comparativa de vendedores: tabla y barras horizontales. Solo admin. |
| `/panel/cierres` | Lista de cierres, botón "Cerrar mes" con vista previa antes de confirmar, y detalle imprimible (resumen general, comercial, gastos, inventario, resultado). El admin ve los botones "Rectificar" e historial. |
| Paneles de inicio (admin y vendedor) | Tarjetas de los últimos 30 días y enlace a informes. |

Gráficos:

- Componentes SVG propios (`BarChart`, `HBarChart`), accesibles: título, tabla alternativa y tooltips.
- Cada uno con un estado vacío ("Sin ventas en este periodo").

Exportación CSV:

- Se genera en el navegador con los datos que la persona ya puede ver, así que respeta RLS.
- Separador `;` y BOM UTF-8, para que Excel en español lo abra bien.
- Un archivo por tabla.

Impresión y PDF:

- Hoja de estilos `@media print` para el informe y el cierre.
- "Guardar como PDF" del navegador.
- Sin librerías nuevas.

Gastos:

- Formulario de alta y edición de gastos (solo en meses abiertos), con la lista de categorías.
- Sin él, "resultado" no se puede alimentar desde la app. Se propone incluirlo porque es pequeño y la fórmula lo necesita.

## 6. Seguridad

- No se usa `service_role` en el frontend.
- Las funciones de informe son `security invoker`: RLS sigue aplicando y además validan el `seller_id` pedido.
- `report_sellers`, `rectify_month_closing` y el cierre de otros vendedores son solo admin.
- `monthly_closings` sigue sin permisos de escritura para `authenticated` y gana el trigger de inmutabilidad.
- El público (anon) no tiene acceso a ninguna de estas funciones.

## 7. Plan de pruebas

**SQL** (`supabase/tests/05_pruebas_fase9.sql`, todo se revierte):

- Daniel ve el consolidado. Any y Even solo lo suyo. Any pidiendo los datos de Even recibe error.
- Integridad: ventas netas = Σ líneas − devoluciones; ganancia = neto − costo; resultado = ganancia − gastos.
- Cobrado = pagos − reembolsos no anulados, por `paid_at`.
- Una compra de stock no cambia el resultado.
- Fechas:
  - venta a las 23:59 del 30-nov frente a 00:00 del 1-dic (hora de Ecuador)
  - 31-dic → 1-ene (cambio de año)
  - medianoche UTC frente a medianoche de Ecuador
- Cierres:
  - no hay duplicados normales
  - UPDATE y DELETE bloqueados
  - la rectificación conserva el original
  - un vendedor no puede rectificar
  - mes en pérdida se puede cerrar
- Cobro después del cierre (P9-A): se cobra en diciembre y el cierre de noviembre no cambia.
- Inventario a fin de mes, reconstruido con movimientos posteriores.

**Navegador**: periodos, filtros, CSV (contenido y permisos), impresión, gráficos con datos y vacíos, cerrar mes, rectificar.
Se prueba con Daniel, Any y Even.

**Regresión**: F3 a F8 completas.

## 8. Documentación

- **Actualizar**: AVANCE, ARQUITECTURA, REQUERIMIENTOS.
- **Crear**:
  - DOCUMENTACION_REPORTES
  - DOCUMENTACION_FORMULAS_FINANCIERAS
  - DOCUMENTACION_CIERRES_MENSUALES
  - DOCUMENTACION_EXPORTACIONES
  - PRUEBAS_FASE_9

## 9. Consulta de solo lectura para producción (opcional)

Para confirmar el estado antes de implementar, pegar en el SQL Editor de Supabase. **No cambia nada.**

```sql
select 'cierres' as dato, count(*)::text as valor from public.monthly_closings
union all select 'categorias_gasto', coalesce(string_agg(distinct expense_category, ', '), '(ninguna)') from public.expenses
union all select 'gastos', count(*)::text from public.expenses
union all select 'fase8_aplicada', (to_regclass('public.sale_payments') is not null)::text
union all select 'pagos_registrados', case when to_regclass('public.sale_payments') is null then 'n/a'
  else (xpath('/row/c/text()', query_to_xml('select count(*) as c from public.sale_payments', false, true, '')))[1]::text end;
```

## 10. Decisión que necesito

1. **Aprobar todo**: P9-A a P9-E, la interfaz de §5 (incluye el formulario de gastos), pruebas y documentación.
2. **Aprobar sin formulario de gastos**: lo mismo, pero gastos sigue siendo solo lectura.
3. **Ajustar**: indicar qué cambiar.

Tras aprobar, la implementación no toca producción. Te entregaré el paquete `07_aplicar_fase9_reportes.sql` para que lo apliques tú.
