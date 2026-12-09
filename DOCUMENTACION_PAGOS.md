# Documentación: pagos (Fase 8)

## 1. Modelo

- Cada pago es una fila en **`sale_payments`**. Nunca se sobrescribe ni se borra.
- `kind = payment` es un abono del cliente; `kind = refund` es un reembolso por devolución o anulación.
- `sales.amount_paid` es un **valor calculado** = abonos − reembolsos no anulados. Lo recalculan las funciones.
- `payment_status` lo calcula la base sobre el **total neto** (total − devoluciones):
  - `pending`: pagado = 0 y hay saldo.
  - `partial`: 0 < pagado < total neto.
  - `paid`: pagado = total neto.
- **Saldo pendiente** = total neto − pagado (columna `balance` de `sales_overview`).

| Campo | Uso |
|---|---|
| `amount` | Mayor que 0, hasta 2 decimales |
| `paid_at` | Fecha del pago: no futura, no anterior a la venta, mes abierto |
| `method` | `cash` (Efectivo), `transfer` (Transferencia), `card` (Tarjeta), `other` (Otro) |
| `reference` | Nº de comprobante o de transferencia (opcional, 120 caracteres) |
| `created_by` | Quién lo registró |
| `voided_at`, `voided_by`, `void_reason` | Anulación del pago, con motivo obligatorio |
| `client_request_id` | Evita registrar dos veces el mismo pago |

## 2. Funciones

| Función | Qué hace |
|---|---|
| `create_sale(...)` | Si hay pago inicial, lo guarda como primer abono |
| `register_payment(venta, monto, fecha, método, referencia, nota, client_request_id)` | Bloquea la venta y valida dueño o admin, venta vigente, monto, fecha y mes abierto. **Rechaza sobrepagos** (monto > saldo). Recalcula pagado y estado |
| `void_payment(pago, motivo)` | Marca el abono como anulado (no lo borra) y recalcula. No anula reembolsos ni pagos de ventas devueltas o anuladas |

## 3. Reglas

- No se puede pagar más que el saldo. No hay anticipos.
- Para corregir un pago equivocado, se anula con motivo y se registra el correcto.
- Solo se registran pagos en ventas vigentes.
- Un mes cerrado bloquea pagos con fecha en ese mes y cambios en sus ventas.
- Si una devolución deja lo cobrado por encima del nuevo total neto, la base **registra el reembolso** de la diferencia. Así el saldo nunca es negativo.

## 4. Ventas anteriores a la Fase 8

- Cada venta con `amount_paid > 0` recibió un abono «Registrado antes de la Fase 8», con la fecha de la venta y su método si se reconoce (si no, «Otro»).
- No cambió ningún importe.
- Las ventas ya devueltas o anuladas con la función antigua quedaron documentadas en `sale_returns` («Registrada antes de la Fase 8»), sin mover stock otra vez.
