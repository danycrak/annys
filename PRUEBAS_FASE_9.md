# Pruebas de la Fase 9: reportes, rentabilidad y cierres

## 1. Resultados en la réplica local (9-dic-2026)

La réplica usa el mismo esquema que producción, con las Fases 2 a 9 aplicadas.

| Prueba | Resultado |
|---|---|
| SQL `supabase/tests/05_pruebas_fase9.sql` | ✅ 47 de 47 |
| Cierre simultáneo del mismo mes (dos sesiones) | ✅ Uno se guarda y el otro recibe "ya está cerrado" |
| Navegador y HTTP de la Fase 9 (`/tmp/f9/e2e9.cjs`) | ✅ 62 de 62 |
| Paquete `07_aplicar_fase9_reportes.sql` aplicado dos veces | ✅ 8 filas `ok = true` cada vez |
| Regresión SQL: Fase 8 65/65, Fase 6 52/52, Fase 5 40/40 | ✅ |
| Regresión SQL Fase 2 | 81 de 83. Las 2 que fallan dependen de datos previos, igual que antes de esta fase |
| Regresión navegador: F8 49/49, F7 63/63, F6 72/72, F5 48/48, F4 72/72, F3 42/42 | ✅ La F4 se ajustó a 7 filas del estado de resultados y a la pestaña Vendedores |
| Lint (oxlint) y build | ✅ Sin avisos |

## 2. Qué cubre el SQL (05_pruebas_fase9.sql)

- **A. Estructura:**
  - Permisos de las funciones; el público no puede usarlas.
  - Las funciones de cálculo interno están cerradas.
  - Las funciones de informe son SECURITY INVOKER.
  - Trigger de inmutabilidad, índice único y categorías de gasto.
- **B. Roles:**
  - Any y Even solo ven lo suyo y reciben 42501 si piden datos del otro.
  - Solo Daniel ve la comparativa.
  - El consolidado es igual a la suma de los vendedores.
  - Se rechazan rangos inválidos.
- **C. Integridad financiera (enero 2021, con datos de prueba):**
  - Las ventas anuladas no cuentan.
  - La devolución es proporcional al descuento.
  - El costo es el histórico.
  - Ganancia bruta = netas − costo; resultado = ganancia − gastos.
  - El cobrado va por **fecha de pago**: el abono de febrero no suma a enero.
  - Pendiente y cobrado no se confunden.
  - Comprar stock no cambia el resultado.
  - Por producto, la suma cuadra con el total.
  - La serie cuadra con el resumen.
- **D. Fechas:**
  - Una venta del 31-dic 23:59 (Ecuador) cuenta en diciembre (cambio de año).
  - Las de 00:00 y 23:30 caen en el día correcto.
  - Los periodos de un día, 7 y 30 días son válidos.
- **E. Cierres:**
  - No se puede cerrar el mes en curso.
  - La vista previa no guarda nada.
  - El cierre coincide con el informe; el pendiente es el saldo a fin de mes.
  - No se cierra dos veces el mismo mes.
  - En un mes cerrado no hay ventas, gastos ni pagos con su fecha, y las ventas siguen bloqueadas.
  - Se puede **cobrar hoy un saldo de un mes cerrado** sin que el cierre cambie.
  - Nadie puede editar ni borrar un cierre, ni siquiera desde el SQL Editor.
  - Un segundo cierre normal falla con 23505.
  - Rectificación: solo el admin, motivo de 10 caracteres o más; el original se conserva; no se rectifica dos veces el mismo cierre.
  - Un mes con pérdida se puede cerrar.
  - Even no puede cerrar los meses de Any y no ve sus cierres.
- **F.** Stock reconstruido a una fecha.
- **G.** Validación de gastos: categoría, descripción, monto y dueño.
- **H.** El público no tiene acceso.

## 3. Qué cubre el navegador (62 pruebas)

- **Any:**
  - Pestañas, rango en la URL y tarjetas iguales a la base.
  - Gráfico y tabla alternativa, estado de resultados y gastos por categoría.
  - CSV (BOM, `;` y coma decimal, sin datos de Even).
  - Periodo vacío.
  - Las 7 vistas de productos y CSV de productos.
  - Bloqueo de `/admin/informes/vendedores`.
  - Gastos: validaciones, alta, edición y borrado.
  - Cierre con vista previa, detalle, impresión (`@media print`), mes ya cerrado y gastos bloqueados.
  - Cobro posterior al cierre.
  - Ni Daniel puede editar un cierre por la API.
- **Daniel:**
  - Consolidado, filtro por vendedor, comparativa y su CSV, productos de todos.
  - Rectificación con motivo, resultado recalculado y original intacto.
  - Cierre del mes de Even y panel administrativo.
- **Even (celular, 390 px):**
  - Solo ve su cierre y no puede abrir el de Any.
  - Su informe tiene solo sus datos.
  - Sin desbordes y panel de vendedor correcto.
- Sin errores en la consola. Los datos de prueba se limpian al final.

## 4. Lo que haces tú en producción

1. **Fase 8 corregida.** Vuelve a correr `supabase/tests/04_pruebas_fase8.sql` (la versión con C06 corregido). Debe dar **65 OK**.
2. **Aplicar la Fase 9.** Pega `supabase/auditoria/07_aplicar_fase9_reportes.sql` en el SQL Editor y pulsa Run.
   - Debe dar **8 filas `ok = true`**.
   - La última fila lista las categorías de gasto antiguas, por ejemplo "Insumos". Es solo informativa.
3. **Pruebas SQL.** Corre `supabase/tests/05_pruebas_fase9.sql`. Debe dar **47 OK**. No deja datos: usa fechas de 2020 y 2021 y lo deshace todo.
4. **Opcional.** `supabase/auditoria/07b_normalizar_categorias_gasto.sql`. Primero la vista previa; luego, si estás de acuerdo, el bloque APLICAR.
5. **Prueba manual con las 3 cuentas:**
   - [ ] Daniel: Informes con "Todos" y con cada vendedor; pestaña Vendedores; exportar CSV y abrirlo en Excel.
   - [ ] Any: Informes y Productos, solo con sus datos; registrar un gasto, editarlo y borrarlo.
   - [ ] Even: igual que Any; no ve nada de Any.
   - [ ] Cerrar **noviembre 2026** solo si ya terminaste de registrar ese mes. Es definitivo; si hay un error, el admin rectifica.
   - [ ] Imprimir o guardar como PDF un informe y un cierre.

## 5. Cómo repetir las pruebas locales

```bash
bash /tmp/f8/correr.sh supabase/tests/05_pruebas_fase9.sql   # sustituye los UUID de producción por los locales
node /tmp/f9/e2e9.cjs                                         # con Vite en :5173 y el proxy en :8000
bash /tmp/f9/conc.sh                                          # dos cierres simultáneos
```
