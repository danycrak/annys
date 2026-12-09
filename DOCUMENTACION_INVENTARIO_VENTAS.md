# Documentación: inventario y ventas (Fase 8)

## 1. Cómo se sincroniza el stock

| Operación | Movimiento | Efecto en stock |
|---|---|---|
| Venta (`create_sale`) | `sale`, uno por producto, `reference_id` = venta | Resta |
| Devolución (`return_sale_items`) | `return`, uno por producto, descripción «Devolución de V-…: motivo» | Suma |
| Anulación (`cancel_sale`) | `return` por lo que quedaba sin devolver, «Anulación de V-…: motivo» | Suma |

- Todo ocurre en una transacción, junto con la venta o la devolución. Si algo falla, se revierte todo.
- Cada movimiento guarda stock anterior y nuevo y el responsable (`created_by`).
- Las restricciones de la base impiden stock negativo y exigen que la cuenta cuadre (anterior ± cantidad = nuevo).

## 2. Concurrencia

- `create_sale` bloquea las filas de los productos en orden. Si dos personas venden la última unidad a la vez, la segunda espera y recibe «Stock insuficiente».
- Las devoluciones bloquean primero la venta. Dos devoluciones simultáneas de la misma unidad: la segunda ve que ya no queda nada por devolver.
- Ambos casos se probaron con dos sesiones reales; ver `PRUEBAS_FASE_8.md`.

## 3. Devoluciones y anulaciones

Tablas `sale_returns` (tipo, motivo, devuelto, reembolso, responsable, fecha) y `sale_return_items` (línea de venta, producto, cantidad, precio).

| Regla | Cómo se cumple |
|---|---|
| No borrar ventas ni detalle | La venta y `sale_items` no cambian; solo se agregan filas |
| Devolución parcial identificada | Cada línea devuelta guarda la línea de venta y la cantidad |
| No devolver dos veces | Se valida cantidad ≤ vendida − ya devuelta, con la venta bloqueada; además, `client_request_id` |
| Trazabilidad | Responsable, fecha y motivo (obligatorio) en `sale_returns`, en el movimiento y en `audit_logs` |
| Importe devuelto | Precio × cantidad con el **descuento proporcional** de la venta. Al devolver lo último, el total neto queda exactamente en 0 |
| Estado | Parcial: sigue `completed` («Devolución parcial»). Total: `returned`. Anulación: `cancelled` |
| Dinero | Si lo cobrado supera el nuevo total neto, se registra el reembolso en `sale_payments` |

La función antigua `return_sale` (Fase 2) sigue disponible y ahora usa la misma lógica, así deja registro.

## 4. Informes y cierre mensual

- `close_month` y el resumen del panel (`getResumenMes`) usan el total neto y restan el costo y las unidades devueltas.
- Los cierres ya hechos no se recalculan.
