# Pruebas de la Fase 8: ventas, pagos, devoluciones e inventario

Fecha: 8-dic-2026. Todo se ejecutó en la **réplica local**:

- Base: imagen oficial de Supabase Postgres, con la línea base de producción y las migraciones.
- Autenticación: GoTrue real.
- API: PostgREST real.
- Navegador: Chrome con Playwright.

**No se ejecutó nada en tu base de producción.** Los resultados de producción dependen de que apliques el paquete 06 y corras las pruebas SQL (sección 4).

## 1. Resumen

| Conjunto | Resultado |
|---|---|
| SQL Fase 8 (`supabase/tests/04_pruebas_fase8.sql`) | ✅ 65 de 65 |
| Concurrencia real con dos sesiones (`/tmp/f8/concurrencia.sh`) | ✅ 2 de 2 |
| Navegador y HTTP Fase 8 | ✅ 49 de 49 |
| Paquete 06 aplicado dos veces seguidas (se puede repetir) | ✅ 8 de 8 filas `ok = true` |
| Regresión SQL: Fase 2 / Fase 5 / Fase 6 | 81 de 83 (ver nota) / ✅ 40 de 40 / ✅ 52 de 52 |
| Regresión navegador: Fases 3 / 4 / 5 / 6 / 7 | ✅ 42 / 72 / 48 / 72 / 63 |
| Vista previa al compartir (Fase 7) | ✅ 12 de 12 |
| Lint (oxlint) y build (Vite) | ✅ sin avisos |

Nota sobre la Fase 2: las 2 pruebas que fallan (10 y C01) **dependen de los datos**. Cuentan las ventas de Any y los totales del mes pasado, y fallan cuando ya existen ventas anteriores. Pasaba lo mismo antes de esta fase.

Pruebas de fases anteriores que se ajustaron porque el comportamiento cambió a propósito:

- **Fase 2, prueba 11:** el pago ahora se registra con `register_payment`, porque el `UPDATE` directo de `amount_paid` quedó cerrado.
- **Fase 2, prueba 08:** la vista de contactos tiene la columna `categories` (Fase 7).
- **Fase 4, pruebas A10, A11 y A12:** ventas usa un rango de fechas en lugar del selector de mes, y el filtro se llama `estado`.

## 2. Concurrencia (dos sesiones a la vez)

1. **Última unidad:**
   - La sesión A vende la última unidad y espera 2 s antes de confirmar.
   - La sesión B intenta vender la misma unidad mientras tanto: queda esperando y, cuando A confirma, recibe «Stock insuficiente… hay 0 y se piden 1».
   - Resultado: stock final 0, una sola venta.
2. **Misma devolución:**
   - Las sesiones C y D devuelven la misma unidad a la vez.
   - C la registra; D recibe «La venta ya está devuelta».
   - Resultado: stock 1, una devolución, un movimiento `return`.

## 3. Detalle

### SQL (04_pruebas_fase8.sql)

| Prueba | Resultado |
|---|---|
| A01 Existen sale_payments, sale_returns y sale_return_items con RLS activa | OK |
| A02 La app solo puede LEER las tablas nuevas; el público no puede nada | OK |
| A03 El monto pagado ya no se puede editar directamente (P8-02) | OK |
| A04 Funciones nuevas: solo usuarios con sesión; las internas, nadie de la app | OK |
| A05 sales_overview aplica la RLS de quien consulta (security_invoker) | OK |
| A06 En todas las ventas existentes, monto pagado = abonos − reembolsos | OK |
| A07 Existen las 3 cuentas (Daniel admin, Any y Even vendedoras) | OK |
| A08 Se crearon los 6 productos de prueba | OK |
| B01 Any vende 2 productos: total del servidor 2×12 + 8 − 2 = 30, pago parcial 10 | OK |
| B02 Precio y costo históricos guardados en sale_items | OK |
| B03 Stock descontado (10→8, 5→4) con movimientos "sale" enlazados a la venta | OK |
| B04 El pago inicial quedó en el historial (10, transferencia, registrado por Any) | OK |
| B05 Enviar dos veces la misma venta no crea otra | OK |
| B06 Any no puede vender un producto de Even | OK |
| B07 Any no puede registrar una venta a nombre de Even | OK |
| B08 Cantidades cero o negativas rechazadas | OK |
| B09 No se puede vender más de lo disponible | OK |
| B10 Si una línea falla se revierte todo (la línea válida tampoco descuenta stock) | OK |
| B11 Producto inactivo rechazado | OK |
| B12 Importes inválidos rechazados (descuento negativo, pagado mayor que total o negativo, 3 decimales) | OK |
| B13 Venta sin productos rechazada | OK |
| B14 Any no puede tocar el detalle, el total, el dueño, el estado ni borrar ventas | OK |
| B15 Any sí puede corregir datos del cliente y observaciones | OK |
| B16 Cambiar precio y costo del producto no altera la venta registrada | OK |
| B17 Even vende y paga completo: estado "paid" | OK |
| B18 Even no ve la venta de Any (ventas, detalle, pagos ni vista) | OK |
| B19 Even no puede editar la venta de Any | OK |
| B20 Daniel vende lo suyo sin pago: estado "pending" y stock 3→2 | OK |
| B21 Daniel ve las ventas de los tres con el nombre del vendedor y el saldo | OK |
| B22 Daniel no puede vender productos de Any a su propio nombre | OK |
| C01 Any no puede cambiar el monto pagado directamente | OK |
| C02 Abono de 5: pagado 15, saldo 15, estado parcial | OK |
| C03 Repetir el mismo abono (doble clic) no lo registra dos veces | OK |
| C04 Sobrepago rechazado (saldo 15, se intenta 15.01) | OK |
| C05 Montos y datos inválidos rechazados (0, negativo, 3 decimales, método, fecha futura o anterior) | OK |
| C06 Even no puede abonar ni anular pagos en la venta de Any | OK |
| C07 Daniel (admin) registra un abono en la venta de Any: pagado 20 | OK |
| C08 Anular un abono exige motivo | OK |
| C09 Abono anulado: se conserva con motivo y responsable, pagado vuelve a 15 | OK |
| C10 No se puede anular dos veces el mismo abono | OK |
| C11 Completar el pago: pagado 30, saldo 0, estado "paid" | OK |
| C12 Con la venta pagada, otro abono es rechazado | OK |
| D01 Venta para devoluciones: 74 pagada, stock cartera 4→1 y bolso 8→7 | OK |
| D02 Devolución parcial de 1 cartera: devuelto 8, reembolso 8, venta sigue vigente | OK |
| D03 Stock repuesto 1→2 con movimiento "return" compensatorio y responsable | OK |
| D04 Quedó registro de la devolución (motivo, responsable, producto, cantidad) y del reembolso | OK |
| D05 La venta original y su detalle no cambiaron | OK |
| D06 Repetir la misma devolución (doble clic) no devuelve stock otra vez | OK |
| D07 No se puede devolver más de lo que queda (quedan 2 carteras, se piden 3) | OK |
| D08 Devolución inválida: producto de otra venta, cantidad 0 o sin motivo | OK |
| D09 Even no puede devolver ni anular ventas de Any | OK |
| D10 Devolver el resto: venta "returned", total neto 0, reembolso 66, nada pendiente | OK |
| D11 Venta devuelta: no admite otra devolución, anulación ni abonos | OK |
| D12 Anular exige motivo | OK |
| D13 Anulación: venta "cancelled", stock repuesto (+2 y +1), reembolso 30, pagado 0 | OK |
| D14 La venta anulada conserva su detalle y sus abonos originales | OK |
| D15 Anular dos veces no devuelve stock otra vez | OK |
| D16 Devolución con descuento: se devuelve 45 (proporcional), sin reembolso, saldo 45 pendiente | OK |
| D17 La función antigua return_sale sigue funcionando y deja registro | OK |
| D18 Los movimientos de cada producto suman exactamente su stock | OK |
| D19 La bitácora registró abonos y devoluciones | OK |
| E01 El cierre mensual resta la devolución parcial (3 collares a 20, se devuelve 1: ventas +40, costo +16) | OK |
| E02 Con el mes cerrado no se puede devolver ni anular esa venta | OK |
| F01 El público no ve ventas, pagos, devoluciones ni la vista de saldos | OK |
| F02 El público no puede vender, abonar, devolver ni anular | OK |

### Navegador y HTTP

| Prueba | Resultado |
|---|---|
| V01 Ventas: botón «Nueva venta» y aviso de WhatsApp | OK |
| V02 Solo mis productos activos con stock (ni inactivos, ni agotados, ni de Even) | OK |
| V03 Sin productos: pide agregar al menos uno | OK |
| V04 Cantidad mayor que el stock marcada como error | OK |
| V05 Resumen en vivo: 2×12 + 8 − 2 = 30 | OK |
| V06 Pago inicial mayor que el total rechazado | OK |
| V07 Confirmación con unidades, total y saldo | OK |
| V08 Venta registrada una sola vez (doble clic), a nombre de Any, total 30, parcial | OK |
| V09 Stock descontado (5→3, 4→3) y aviso de éxito | OK |
| V10 Detalle: productos con costo histórico, saldo 20, pago inicial y observaciones | OK |
| V11 Abono mayor que el saldo rechazado en el formulario | OK |
| V12 Abono de 5: saldo 15 y referencia en el historial | OK |
| V13 Anular un pago exige motivo | OK |
| V14 Pago anulado: queda tachado con motivo y el saldo vuelve a 20 | OK |
| V15 Pagar el saldo completo: venta «Pagada» y sin botón de pago | OK |
| V16 No deja devolver más de lo vendido | OK |
| V17 Vista previa: se descuenta 11.25 (descuento proporcional) y hay reembolso | OK |
| V18 Devolución parcial: stock 3→4, insignia «Devolución parcial», reembolso registrado | OK |
| V19 Anulación: «Anulada», stock repuesto (bolso 5, cartera 4), sin acciones, original conservada | OK |
| V20 Venta sin pago: «Por cobrar» con saldo 8 | OK |
| V21 Si otro movimiento dejó sin stock, el servidor rechaza y se queda en el formulario | OK |
| V22 Historial con la anulada y la pendiente; sin columna Vendedor para Any | OK |
| V23 Filtro «Con saldo pendiente»: aparece la pendiente, no la anulada | OK |
| V24 Filtro «Anuladas» | OK |
| V25 Búsqueda por número de venta | OK |
| V26 Rango de fechas sin ventas: mensaje vacío | OK |
| V27 Even no puede ver la venta de Any (detalle) | OK |
| V28 El historial de Even no muestra ventas de Any | OK |
| V29 Even solo ve sus productos para vender | OK |
| V30 Daniel ve todas las ventas con columna Vendedor | OK |
| V31 Filtro por vendedor (Even): no aparecen las de Any | OK |
| V32 Daniel abre la venta de Any y ve el vendedor y el costo | OK |
| V33 Daniel registra un abono en la venta de Any (queda como responsable) | OK |
| V34 En «Nueva venta» Daniel solo ve sus propios productos | OK |
| V35 Daniel vende lo suyo pagado completo | OK |
| V36 La actividad reciente enlaza al detalle de la venta | OK |
| V37 Celular: formulario de venta sin desbordes horizontales | OK |
| V38 Celular: detalle de venta sin desbordes | OK |
| H01 Any no puede vender el producto de Even por la API | OK |
| H02 Any no puede registrar a nombre de Even por la API | OK |
| H03 Any no puede cambiar el monto pagado directamente | OK |
| H04 Any no puede alterar el costo histórico | OK |
| H05 Any no puede insertar pagos directamente | OK |
| H06 Even no puede abonar en la venta de Any | OK |
| H07 Even no lee la venta de Any en la vista | OK |
| H08 El público no ve saldos ni pagos y no puede abonar | OK |
| H09 El catálogo público sigue sin costos | OK |
| Z01 Sin errores en la consola del navegador | OK |
| Z02 Limpieza de datos de prueba | OK |

## 4. Lo que tienes que hacer tú (producción)

1. En el SQL Editor de Supabase, ejecuta todo `supabase/auditoria/06_aplicar_fase8_ventas.sql`. Deben salir **8 filas con `ok = true`**.
2. Ejecuta todo `supabase/tests/04_pruebas_fase8.sql`. La fila 0 debe decir `65 OK, 0 fallidas`.
   - Usa tus cuentas reales y lo deshace todo al terminar.
   - Si tu mes pasado ya está cerrado, la parte E aparece como «omitida».
3. Con la app (`npm run dev`), prueba con datos reales:
   - [ ] Any registra una venta de 2 productos con pago parcial y el stock baja.
   - [ ] Any registra un abono con referencia y luego completa el pago.
   - [ ] Any anula un abono con motivo y el saldo sube.
   - [ ] Any devuelve 1 unidad: el stock sube y aparece «Devolución parcial».
   - [ ] Any anula una venta: el stock vuelve y la venta queda «Anulada» (no se borra).
   - [ ] Even no ve las ventas de Any (abrir el enlace de una venta de Any muestra «Venta no encontrada»).
   - [ ] Daniel ve todas, filtra por vendedor y fecha, y registra un abono en una venta de Any.
   - [ ] Desde el celular, registrar una venta es cómodo.
   - [ ] Inventario muestra los movimientos «Venta» y «Devolución» con su responsable.

Si algo falla, copia el mensaje o una captura y lo reviso.

## 5. Limitaciones

- En producción solo se verificará lo que corras tú (secciones 4.1 y 4.2); aquí no tengo acceso a tu base.
- La prueba de concurrencia necesita dos sesiones simultáneas. No está en el archivo SQL, que corre en una sola sesión: se ejecutó solo en la réplica.
