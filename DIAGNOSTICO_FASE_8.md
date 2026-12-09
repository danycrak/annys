# Diagnóstico Fase 8: ventas, pagos e inventario

Fecha: 8-dic-2026. Etapa 1 (diagnóstico) y etapa 2 (propuesta). **No se modificó código, base de datos, funciones ni RLS.**

## 1. Cómo se inspeccionó

- Estructura, restricciones, índices, disparadores, políticas RLS, permisos y funciones: inspeccionados en la réplica local, que tiene la línea base de producción más las migraciones ya aplicadas en tu Supabase (fases 2, 3, 5, 6 y 7).
- Desde aquí no tengo acceso a tu base de producción. La sección 8 trae una consulta de solo lectura para confirmar que producción coincide.
- Frontend revisado: `SalesPage.jsx`, `panelService.js` (`listSales`, informes, actividad), `useFiltrosPanel`, `AuthContext`, componentes del panel (Fase 4) y de productos/inventario (Fase 6).

## 2. Nombres reales de los campos

| Concepto | Tabla.campo real |
|---|---|
| Vendedor | `sales.seller_id` (FK a `profiles`) |
| Fecha de venta | `sales.sale_date` (timestamptz) |
| Número visible | `sales.sale_number` (V-000001, secuencia, único) |
| Subtotal / descuento / total | `sales.subtotal`, `sales.discount`, `sales.total` |
| Monto pagado | `sales.amount_paid` |
| Estado del pago | `sales.payment_status`: `pending`, `partial`, `paid` |
| Estado de la venta | `sales.sale_status`: `completed`, `cancelled`, `returned` |
| Método de pago | `sales.payment_method` (texto libre) |
| Cliente | `sales.customer_name`, `sales.customer_phone` |
| Observaciones | `sales.notes` |
| Idempotencia | `sales.client_request_id` (único por vendedor) |
| Precio unitario histórico | `sale_items.unit_price` |
| Costo unitario histórico | `sale_items.unit_cost` |
| Total por producto | `sale_items.line_total` |
| Nombre congelado | `sale_items.product_name` |
| Movimiento de venta | `inventory_movements` con `movement_type = 'sale'`, `reference_id = sales.id` |
| Movimiento compensatorio | `movement_type = 'return'` |

No hace falta crear columnas duplicadas para nada de lo anterior.

## 3. Lo que ya está bien (no se toca)

| Ref. | Hallazgo |
|---|---|
| D8-01 | `create_sale` ya es transaccional: valida usuario activo, propiedad, producto activo y stock, calcula subtotal y total en el servidor, congela precio y costo, registra movimientos y descuenta stock en una sola transacción. |
| D8-02 | Condiciones de carrera: bloquea los productos con `FOR UPDATE` en orden por id. Dos ventas simultáneas de las últimas unidades: la segunda espera y falla con «Stock insuficiente». |
| D8-03 | Stock negativo imposible: además de la validación, hay CHECK `new_stock >= 0` en movimientos y la cuenta `previous ± quantity = new` está forzada por CHECK. |
| D8-04 | Envío duplicado: `client_request_id` + índice único devuelve la misma venta con `duplicated: true`. |
| D8-05 | `sale_items` es de solo lectura para `authenticated` (sin INSERT/UPDATE/DELETE). El costo histórico no se puede alterar desde el navegador. |
| D8-06 | Nadie tiene DELETE sobre `sales` ni `sale_items`. Las FK son RESTRICT. |
| D8-07 | `anon` no tiene permisos sobre `sales`, `sale_items`, `inventory_movements` ni `cost_price`. |
| D8-08 | RLS: cada vendedor solo ve sus ventas; el admin ve todas. Meses cerrados bloquean ventas y cambios. |
| D8-09 | Cada cambio en `sales` queda en `audit_logs` (dato anterior y nuevo, usuario, fecha). |

## 4. Problemas encontrados

| Ref. | Problema | Riesgo |
|---|---|---|
| P8-01 | **No hay historial de abonos.** Solo existe `amount_paid`; cada pago lo sobrescribe. No hay fecha ni referencia por abono. El único rastro es `audit_logs`, que no es consultable por el vendedor. | Trazabilidad de cobros |
| P8-02 | `authenticated` puede hacer `UPDATE` directo de `amount_paid`. Un vendedor podría bajar lo cobrado sin dejar abono, o cambiarlo en ventas anuladas. | Integridad de pagos |
| P8-03 | **No hay devoluciones parciales.** `return_sale` devuelve toda la venta. No existe dónde registrar qué productos y cantidades se devolvieron. | Requisito 8 |
| P8-04 | La anulación guarda el motivo solo como texto añadido a `notes`; no registra el responsable de forma consultable. | Trazabilidad |
| P8-05 | Al devolver o anular una venta pagada no se registra el reembolso: `amount_paid` sigue igual. | Exactitud de importes |
| P8-06 | `create_sale` acepta `p_seller_id`: el admin puede registrar ventas a nombre de otro vendedor (decisión de la Fase 2). El prompt pide asignar siempre al usuario autenticado. | Regla de negocio |
| P8-07 | El panel de ventas (Fase 4) es solo lectura: no hay formulario, detalle, pagos ni anulación. Filtra por mes, no por rango de fechas, y no tiene búsqueda. | Funcionalidad |
| P8-08 | `close_month` e informes ignoran devoluciones parciales (no existen aún). Si se agregan, deben restarlas. | Informes |

## 5. Propuesta de base de datos (migración `20261208140000`, paquete `06_aplicar_fase8_ventas.sql`)

Nada se borra ni se reconstruye. Solo se agregan tablas y funciones, y se quita un permiso.

### P8-A Historial de pagos (resuelve P8-01, P8-02)

Tabla nueva `sale_payments`:

| Campo | Uso |
|---|---|
| `id`, `sale_id` (FK RESTRICT), `seller_id` | Venta y dueño (para RLS) |
| `kind` | `payment` (abono) o `refund` (reembolso) |
| `amount` | Mayor que 0 |
| `paid_at` | Fecha del pago (no futura, mes abierto) |
| `method` | `cash`, `transfer`, `card`, `other` (en pantalla: Efectivo, Transferencia, Tarjeta, Otro) |
| `reference` | Nº de comprobante o transferencia (opcional) |
| `notes`, `created_by`, `created_at` | Trazabilidad |
| `client_request_id` | Evita abonos duplicados por doble clic |
| `voided_at`, `voided_by`, `void_reason` | Un pago mal registrado se **anula con motivo**, no se borra |

- RLS: lectura solo del dueño y del admin. Sin INSERT, UPDATE ni DELETE directos; todo por funciones.
- `sales.amount_paid` se mantiene como valor calculado = abonos − reembolsos no anulados. `payment_status` lo sigue calculando el disparador existente.
- Se **revoca** `UPDATE (amount_paid)` a `authenticated`. Los demás campos editables (cliente, teléfono, notas) siguen igual.
- Ventas anteriores con `amount_paid > 0`: se crea un abono «Registrado antes de la Fase 8» con la fecha de la venta, para que el historial cuadre. No cambia ningún importe.
- Funciones nuevas:
  - `register_payment(venta, monto, fecha, método, referencia, notas, client_request_id)`: bloquea la venta, valida dueño o admin, venta `completed`, mes abierto, y que el monto no supere el saldo. **No se permiten sobrepagos.**
  - `void_payment(pago, motivo)`: anula un abono con motivo y recalcula.
- `create_sale` registra el pago inicial como primer abono en `sale_payments`.

### P8-B Devoluciones parciales y anulaciones (resuelve P8-03, P8-04, P8-05)

Tablas nuevas:

- `sale_returns`: `id`, `sale_id`, `seller_id`, `kind` (`return` o `cancellation`), `reason` (obligatorio), `refund_amount`, `created_by`, `created_at`, `client_request_id`.
- `sale_return_items`: `return_id`, `sale_item_id`, `product_id`, `quantity`, `unit_price`, `line_total`.

Funciones:

- `return_sale_items(venta, [{sale_item_id, quantity}], motivo, reembolso, método)`:
  - Bloquea venta y productos en orden.
  - Valida que lo devuelto no supere lo vendido menos lo ya devuelto. **Esto impide devolver inventario dos veces.**
  - Registra un movimiento `return` por producto (compensatorio, con responsable).
  - Si se devuelve todo, la venta pasa a `returned`. Si es parcial, queda `completed` y se muestra «Devolución parcial».
  - El valor devuelto aplica proporcionalmente el descuento de la venta.
  - Si lo cobrado supera el nuevo total neto, exige registrar el reembolso (queda en `sale_payments` como `refund`).
- `cancel_sale(venta, motivo)`: anulación completa. Devuelve todo el stock pendiente, registra el reembolso de lo cobrado y deja la venta `cancelled`. La venta y sus detalles originales se conservan.
- La función anterior `return_sale` no se borra; se le quita el permiso de ejecución a `authenticated` para que solo se usen las nuevas.
- No se agrega un estado nuevo al CHECK de `sale_status`.

### P8-C Vendedor de la venta (P8-06)

- Se mantiene la regla actual: un vendedor nunca puede registrar a nombre de otro (ya lo bloquea el servidor). Solo el admin podría hacerlo, como se aprobó en la Fase 2.
- La pantalla siempre registra la venta a nombre de quien inició sesión y no ofrece elegir vendedor.

### P8-D Vista de consulta `sales_overview` (con `security_invoker`, respeta RLS)

Por venta: datos de `sales` + unidades, valor devuelto, total neto, cobrado, **saldo pendiente = total neto − pagado**, y si tiene devolución parcial. Solo para `authenticated`; `anon` no tiene acceso.

### P8-E Informes y cierre mensual (P8-08)

`close_month` y el resumen del panel restarán las devoluciones parciales (ventas, costo vendido y unidades). Los cierres ya hechos no se recalculan.

## 6. Propuesta de interfaz

| Ruta | Contenido |
|---|---|
| `/panel/ventas` | `SalesDashboard`: tarjetas (ventas, cobrado, por cobrar, nº de ventas) + `SalesFilters` (desde/hasta, vendedor solo admin, estado de pago, estado de venta, búsqueda por nº o cliente) + `SalesTable` con `PaymentStatusBadge`. Botón «Nueva venta». |
| `/panel/ventas/nueva` | `SaleForm`: `SaleProductSelector` (solo tus productos activos con stock, buscador, cantidad máxima = stock), fecha, cliente, teléfono, observaciones, descuento opcional, pago inicial y método. `SaleSummary` con subtotales y total en vivo. Confirmación antes de guardar; botón bloqueado mientras se envía; un `client_request_id` por formulario. |
| `/panel/ventas/:id` | `SaleDetail`: productos, cantidades, precio y costo históricos (solo dueño y admin), subtotales, total, pagado, saldo, estados, observaciones, historial de abonos y devoluciones. `PaymentForm` para abonar. `SaleCancellationDialog` para devolución parcial o anulación con motivo. |

- Totales en pantalla son solo vista previa; el servidor recalcula y manda.
- Mensajes de éxito y error con el sistema de avisos actual; diseño Fase 4, responsive.
- El catálogo público no cambia; no se muestran costos ni ganancias.

## 7. Pruebas previstas

- **SQL** (réplica local, transacciones revertidas): ventas de Daniel, Any y Even; varios productos; vender ajenos; stock insuficiente; cantidades ≤ 0; importes negativos; doble envío; dos sesiones simultáneas por la última unidad; falla a mitad que revierte todo; costo histórico tras cambiar el producto; abonos parciales y completos; sobrepago rechazado; anular abono; devolución parcial, doble devolución rechazada, anulación con reembolso; acceso cruzado entre vendedores; `anon` sin acceso.
- **Navegador**: registrar venta, abonar, completar pago, devolver, anular, filtros y permisos con las tres cuentas.
- **Regresión**: fases 3 a 7.
- Resultados reales en `PRUEBAS_FASE_8.md`. Documentos: `DOCUMENTACION_VENTAS.md`, `DOCUMENTACION_PAGOS.md`, `DOCUMENTACION_INVENTARIO_VENTAS.md`, más `AVANCE`, `ARQUITECTURA` y `REQUERIMIENTOS`.

## 8. Consulta de solo lectura para confirmar producción

Pégala en el SQL Editor. No cambia nada.

```sql
select 'sales' as tabla, count(*) as filas,
       count(*) filter (where amount_paid > 0) as con_pago,
       count(*) filter (where sale_status <> 'completed') as anuladas_o_devueltas
from public.sales
union all
select 'sale_items', count(*), null, null from public.sale_items
union all
select 'movimientos_venta', count(*), null, null
from public.inventory_movements where movement_type in ('sale', 'return')
union all
select 'create_sale_existe', count(*), null, null
from pg_proc where proname = 'create_sale'
union all
select 'tabla_sale_payments_existe', count(*), null, null
from pg_tables where schemaname = 'public' and tablename = 'sale_payments';
```

Esperado: `create_sale_existe = 1` y `tabla_sale_payments_existe = 0`.
