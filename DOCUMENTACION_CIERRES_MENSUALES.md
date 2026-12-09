# Cierres mensuales (Fase 9)

Un cierre guarda, de forma **definitiva**, el resultado de un mes de un vendedor.
Después de cerrar, ese mes queda bloqueado: no se registran ni cambian ventas, gastos, pagos ni movimientos con fechas de ese mes.

## 1. Cómo se cierra

1. Ve a **Informes → Cierres mensuales** (`/panel/cierres`).
2. Elige el mes. Solo se pueden cerrar meses ya terminados. Si eres el admin, elige también el vendedor.
3. Pulsa **Ver vista previa**. Se muestran las mismas cifras que se guardarán; todavía no se guarda nada.
4. Pulsa **Cerrar el mes**. Se abre el detalle imprimible del cierre.

Quién puede cerrar:

- Cada vendedor puede cerrar sus propios meses.
- El admin puede cerrar los de cualquier vendedor.
- La base rechaza (42501) a un vendedor que intente cerrar el mes de otro.

## 2. Qué se guarda

La fila de `monthly_closings` guarda estas columnas:

| Columna | Contenido |
|---|---|
| `total_sales` | Ventas netas |
| `total_cost` | Costo de ventas |
| `gross_profit` | Ganancia bruta |
| `total_expenses` | Gastos |
| `net_profit` | Resultado (puede ser **negativo**) |
| `amount_collected` | **Pagos** recibidos en el mes, por `paid_at`. Los reembolsos van aparte en el snapshot |
| `amount_pending` | Saldo de las ventas del mes al último día del mes |
| `inventory_value` | Stock al fin del mes × costo vigente al cerrar |

El campo `snapshot` (JSON, `formula_version: 2`) guarda:

- **General:** ventas brutas, devoluciones, netas, costo, ganancia, gastos y resultado.
- **Comercial:** número de ventas, devueltas y anuladas; unidades; descuentos; ticket promedio; margen; pagos, reembolsos y cobrado neto.
- **Gastos:** `expenses_by_category`.
- **Inventario:** `products_registered`, `products_active`, `units_in_stock`, `out_of_stock`, `low_stock` y `value_at_cost`, todo a fin de mes.
- **Productos:** una línea por producto vendido, con unidades, ingreso, costo y ganancia.
- **Claves de la versión 1**, para que las pantallas antiguas sigan funcionando.

Las fórmulas están en `DOCUMENTACION_FORMULAS_FINANCIERAS.md`.

## 3. Inmutabilidad

- `authenticated` solo tiene SELECT. La única forma de escribir es con `close_month` y `rectify_month_closing`.
- El trigger `monthly_closings_immutable` impide **cualquier** UPDATE o DELETE, incluso desde el SQL Editor.
  - Única excepción: marcar `superseded_by` desde la rectificación.
- El índice único parcial `monthly_closings_normal_unique_idx` permite **un solo cierre normal** por vendedor y periodo.
- Si se piden dos cierres a la vez, un bloqueo (`pg_advisory_xact_lock`) deja pasar solo uno. Probado con dos sesiones.

## 4. Rectificación (solo admin)

Sirve para corregir un cierre cuando se descubre un error, por ejemplo una factura registrada tarde.

1. En el detalle del cierre, pulsa **Rectificar**. El motivo es obligatorio y debe tener al menos 10 caracteres.
2. `rectify_month_closing` recalcula el mes con los datos actuales y **crea un cierre nuevo** con estos datos:
   - `closing_kind = 'rectification'`
   - `rectifies_id` apuntando al original
   - el motivo
   - en `snapshot.previous`, las cifras anteriores
3. El original **no se toca**: solo queda marcado como sustituido (`superseded_by`). Siempre se rectifica el cierre vigente.
4. El mes **sigue cerrado**. Para meter un dato tardío hace falta corregirlo con SQL como admin, con la autorización correspondiente, antes de rectificar. Reabrir meses no está en el alcance de esta fase.

## 5. Después de cerrar

| Operación con fecha del mes cerrado | ¿Permitida? |
|---|---|
| Nueva venta, gasto o movimiento | No |
| Editar o borrar un gasto | No |
| Devolver o anular una venta | No |
| Abono **con fecha actual** a una venta del mes cerrado | **Sí**. Cuenta como cobrado del mes actual y el cierre no cambia |
| Abono con fecha dentro del mes cerrado | No |
| Anular un abono cuyo `paid_at` está en un mes cerrado | No |

Cómo funciona por dentro:

- `recalc_sale_paid` marca la transacción.
- `guard_sales_update` acepta entonces **solo** el cambio de `amount_paid` y `payment_status` en una venta de un mes cerrado.
- Desde la app nadie puede editar `amount_paid` directamente.

## 6. Cierres anteriores a la Fase 9

Si existe un cierre con `formula_version` menor que 2, el detalle muestra solo las columnas guardadas, con un aviso de que faltan detalles.
En ese caso, `amount_collected` es "lo pagado de las ventas del mes", la definición antigua.
