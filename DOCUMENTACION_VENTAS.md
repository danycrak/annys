# Documentación: ventas (Fase 8)

## 1. Qué es una venta en ANNYS

Una venta es una operación **confirmada por el vendedor** y registrada en el panel. Un contacto por WhatsApp no es una venta.
Al registrarla, el stock se descuenta y queda un movimiento de inventario por producto.

## 2. Tablas y campos reales

| Tabla | Campos clave |
|---|---|
| `sales` | `seller_id`, `sale_date`, `sale_number` (V-000001), `customer_name`, `customer_phone`, `subtotal`, `discount`, `total`, `amount_paid`, `payment_status` (`pending`, `partial`, `paid`), `sale_status` (`completed`, `cancelled`, `returned`), `payment_method`, `notes`, `client_request_id` |
| `sale_items` | `product_id`, `product_name`, `quantity`, `unit_price`, `unit_cost`, `line_total` (precio, costo y nombre **congelados** al vender) |
| `sale_payments` (nueva) | Abonos y reembolsos. Ver `DOCUMENTACION_PAGOS.md` |
| `sale_returns`, `sale_return_items` (nuevas) | Devoluciones y anulaciones. Ver `DOCUMENTACION_INVENTARIO_VENTAS.md` |
| `sales_overview` (vista) | Venta + unidades, devuelto, **total neto**, **saldo**, `has_partial_return`, `seller_name` |

- **Total neto** = `total` − devoluciones.
- **Saldo pendiente** = total neto − `amount_paid`.
- `sale_status = completed` se muestra como «Vigente». Una devolución parcial deja la venta vigente, con la insignia «Devolución parcial».

## 3. Registrar una venta: `create_sale`

```
create_sale(p_client_request_id uuid, p_items jsonb [{product_id, quantity}], p_customer_name, p_customer_phone,
            p_sale_date, p_discount, p_amount_paid, p_payment_method, p_notes, p_seller_id)
```

En **una sola transacción**:

1. Comprueba que el usuario tenga sesión y esté activo.
2. Comprueba que la venta sea a su nombre. Solo el admin puede usar `p_seller_id`; la pantalla nunca lo envía.
3. Rechaza:
   - Fecha futura o de un mes cerrado.
   - Lista vacía.
   - Cantidades ≤ 0.
   - Importes con más de 2 decimales.
4. Bloquea los productos (`FOR UPDATE`, en orden) y valida que:
   - Existan.
   - Sean del vendedor.
   - Estén activos.
   - Tengan stock suficiente.
5. Calcula subtotal y total **en el servidor** con el `sale_price` vigente. Valida:
   - 0 ≤ descuento ≤ subtotal.
   - 0 ≤ pagado ≤ total.
6. Inserta la venta, el detalle (precio y costo congelados), el pago inicial en `sale_payments` y los movimientos `sale`. Después descuenta el stock.
7. Idempotencia: el mismo `client_request_id` devuelve la venta existente (`duplicated: true`).

Si algo falla, **no queda nada a medias**: ni venta, ni detalle, ni movimiento, ni stock descontado.

## 4. Permisos

| Quién | Puede |
|---|---|
| Público (sin sesión) | Nada: sin acceso a ventas, pagos, devoluciones ni a la vista |
| Vendedor | Ver y operar **solo sus ventas**. Vender solo sus productos. Corregir cliente, teléfono y observaciones |
| Admin (Daniel) | Ver todas las ventas. Registrar abonos, devoluciones y anulaciones en cualquiera. Vender sus propios productos |

Nadie de la app puede:

- Insertar, cambiar ni borrar `sale_items`.
- Cambiar total, dueño, estado ni monto pagado de `sales`.
- Borrar ventas.
- Escribir directamente en las tablas nuevas.

Todo cambio queda en `audit_logs`.

## 5. Pantallas

| Ruta | Contenido |
|---|---|
| `/panel/ventas` | Indicadores del periodo (vendido neto, cobrado, por cobrar, devueltas o anuladas) e historial. Filtros: desde/hasta (por defecto, mes en curso), estado (con saldo, por cobrar, parcial, pagadas, devueltas, anuladas), vendedor (solo admin) y búsqueda por número o cliente |
| `/panel/ventas/nueva` | Formulario: productos propios activos con stock, cantidades (no superan el stock), fecha, descuento, cliente, teléfono, observaciones y pago inicial con método. Resumen en vivo, confirmación y bloqueo mientras guarda |
| `/panel/ventas/:id` | Detalle: importes, costo y ganancia (solo dueño y admin), cliente, productos con precio y costo históricos, pagos, devoluciones. Acciones: registrar pago, devolución, anular venta, anular pago |

Los importes de la pantalla son una **vista previa**: el servidor recalcula todo.

## 6. Limitaciones conocidas

- La lista muestra como máximo 500 ventas por consulta; con más, hay que acortar el periodo.
- Las cifras del panel y de informes se calculan en el navegador hasta un límite de 1000 filas por consulta (igual que en la Fase 4).
- No hay edición de los productos o cantidades de una venta: se corrige con devolución o anulación y una venta nueva.
- No hay anticipos (pagos antes de la venta) ni pagos mayores que el saldo.
