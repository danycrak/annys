# Pruebas · Fase 6 (productos, fotos e inventario)

Fecha: 8-dic-2026. Las secciones 1, 2 y 3 se **ejecutaron de verdad** en una réplica local de tu base
(migraciones hasta la Fase 6, Supabase Auth real en contenedor, PostgREST real y cuentas de prueba con los
mismos roles: Daniel admin, Any y Even vendedoras). **No se ejecutaron en producción.** La sección 4 es lo que
falta comprobar con tus cuentas reales.

Nota sobre Storage: en la réplica, Storage se emuló con un proxy que aplica **la misma regla** que las
políticas reales (llama a `can_manage_product_image` con el token del usuario), el límite de 5 MB y los tipos
JPG/PNG/WebP. Las políticas reales de Storage se validan en producción con la prueba 4.4.

## 1. Pruebas SQL · `supabase/tests/03_pruebas_fase6.sql`

### Resultado en la réplica: 52 de 52 OK

Usan los perfiles reales de Daniel, Any y Even y **revierten todo al terminar**. Prefijos: A estructura,
B productos, C inventario, D admin, E fotos, F público.

| Prueba | Resultado |
|---|---|
| A01 El público no lee products ni product_images directamente (P6-01) | ✅ |
| A02 inventory_movements.created_by existe con su trigger (P6-02) | ✅ |
| A03 Trigger de rutas y máximo de fotos (P6-03) | ✅ |
| A04 Funciones de fotos solo para usuarios con sesión (P6-04) | ✅ |
| A05 Restricciones de nombre y descripción del producto (P6-06) | ✅ |
| A06 Nadie de la app puede editar ni borrar movimientos ni borrar productos | ✅ |
| A07 Existen las 3 cuentas (Daniel admin, Any y Even vendedoras) | ✅ |
| B01 Any y Even registran productos propios | ✅ |
| B02 Stock inicial registrado como movimiento, con Any como responsable | ✅ |
| B03 Any no puede registrar un producto a nombre de Even | ✅ |
| B04 Any no puede cambiar el dueño de su producto | ✅ |
| B05 Any no puede editar el producto de Even (0 filas) | ✅ |
| B06 Any no ve el producto de Even | ✅ |
| B07 Any edita nombre, precio, costo, mínimo y estado de su producto | ✅ |
| B08 Any no puede editar el stock directamente | ✅ |
| B09 Nombre en blanco o de 1 carácter rechazado | ✅ |
| B10 Descripción de más de 2000 caracteres rechazada | ✅ |
| B11 Precio o stock inicial negativos rechazados | ✅ |
| B12 Nadie puede borrar productos | ✅ |
| C01 Entrada de mercancía sin motivo (opcional): +3 | ✅ |
| C02 Salida sin motivo rechazada | ✅ |
| C03 Salida con motivo: -2 | ✅ |
| C04 Salida mayor que el stock rechazada | ✅ |
| C05 Corrección por conteo sin motivo rechazada | ✅ |
| C06 Corrección por conteo (ajuste negativo): stock contado 4 | ✅ |
| C07 Corrección por conteo (ajuste positivo): stock contado 9 | ✅ |
| C08 Cantidad negativa o cero rechazada | ✅ |
| C09 Stock final y movimientos cuadran (5 → 8 → 6 → 4 → 9) | ✅ |
| C10 Cada movimiento de Any guarda a Any como responsable y el motivo | ✅ |
| C11 Any no puede mover el inventario de Even | ✅ |
| C12 Any no ve los movimientos de Even | ✅ |
| C13 Any no puede editar ni borrar movimientos | ✅ |
| C14 Any no puede insertar movimientos a mano | ✅ |
| D01 Daniel mueve el inventario de Even: dueño Even, responsable Daniel | ✅ |
| D02 Daniel ve los productos y movimientos de todos | ✅ |
| D03 Daniel crea un producto a nombre de Even; el stock inicial lo registra Daniel | ✅ |
| D04 Daniel edita el producto de Any | ✅ |
| E01 Any registra fotos de su producto | ✅ |
| E02 Foto con ruta de otro vendedor rechazada (P6-03) | ✅ |
| E03 Foto con ruta de otro producto o subcarpeta rechazada | ✅ |
| E04 Any no puede poner fotos en el producto de Even | ✅ |
| E05 Cambiar la foto principal en un paso (P6-04) | ✅ |
| E06 Queda una sola principal y es la nueva | ✅ |
| E07 Reordenar las fotos | ✅ |
| E08 Reordenar con una lista incompleta rechazado | ✅ |
| E09 Máximo 8 fotos por producto | ✅ |
| E10 Any elimina una foto de su producto | ✅ |
| E11 Even no puede cambiar la principal ni borrar fotos de Any | ✅ |
| F01 El público no puede leer la tabla products (ni el stock exacto) | ✅ |
| F02 El catálogo público no tiene columnas de costo ni stock | ✅ |
| F03 El producto inactivo de Any no sale en el catálogo; el activo de Even sí | ✅ |
| F04 El público no puede mover inventario | ✅ |

## 2. Pruebas de navegador y API · `e2e6.cjs` (réplica local)

### Resultado: 72 de 72 OK

S = Any (vendedora) en el navegador, H = peticiones directas a la API (intentos de saltarse la interfaz),
A = Daniel (admin), M = celular (390 px), P = público, Z = consola sin errores.

| Prueba | Resultado |
|---|---|
| S01 Any ve solo sus 4 productos, botón "Nuevo producto" y sin aviso de "vista de consulta" | ✅ |
| S02 Aviso de stock: 1 con stock bajo (Billetera 2/2) | ✅ |
| S03 Columna Vendedor oculta para Any | ✅ |
| S04 Ordenar por precio (mayor a menor) | ✅ |
| S04b El orden queda en la URL | ✅ |
| S05 Formulario sin selector de vendedor para Any | ✅ |
| S06 Validación: nombre y precio obligatorios | ✅ |
| S07 Aviso cuando el precio es menor que el costo | ✅ |
| S07b Ganancia por unidad calculada | ✅ |
| S08 Producto creado a nombre de Any, nombre limpio, precio 25.50, costo 12, stock 3 | ✅ |
| S09 Stock inicial registrado como entrada con responsable Any | ✅ |
| S10 Aviso "Producto creado" y sección de fotos vacía | ✅ |
| S11 Dos fotos subidas, la primera es la principal | ✅ |
| S12 Ruta {vendedor}/{producto}/archivo y formato WebP optimizado | ✅ |
| S13 Foto grande reducida a 1600 px como máximo | ✅ |
| S14 Rechaza archivo falso, GIF y foto de más de 5 MB con mensajes claros | ✅ |
| S14b Ninguna de esas se guardó | ✅ |
| S15 Tercera foto (WebP) | ✅ |
| S16 Cambiar foto principal (una sola principal) | ✅ |
| S17 Reordenar con flechas | ✅ |
| S18 Eliminar foto principal: registro y archivo borrados, la siguiente pasa a principal | ✅ |
| S19 La foto se ve públicamente por su URL | ✅ |
| S20 Editar nombre, precio y destacado (stock intacto) | ✅ |
| S21 El formulario de edición no permite cambiar el stock | ✅ |
| S22 Entrada de 2 unidades: stock 5 | ✅ |
| S23 Salida mayor que el stock: rechazada en pantalla | ✅ |
| S24 Salida sin motivo: pide el motivo | ✅ |
| S25 Salida de 1 con motivo: stock 4 | ✅ |
| S26 Corrección por conteo a 7: stock 7 | ✅ |
| S27 Historial: 4 movimientos con responsable y motivo | ✅ |
| S28 Integridad: el último stock del historial coincide con el producto (7) | ✅ |
| S29 Desactivar con confirmación (no se borra) | ✅ |
| S30 Inactivo: no aparece en el catálogo público | ✅ |
| S31 Reactivado: aparece en el catálogo con su foto principal y sin costo | ✅ |
| S32 Movimiento desde la lista de productos: stock 8 | ✅ |
| S33 Any abre un producto de Even: "Producto no encontrado" | ✅ |
| S34 Inventario: "Registrar movimiento" deshabilitado hasta elegir producto | ✅ |
| S35 Filtro por producto: historial de ese producto (5 movimientos) | ✅ |
| S36 Salida de todo el stock: 0 (nunca negativo) | ✅ |
| S37 Any no ve columna de vendedor ni movimientos ajenos | ✅ |
| H01 Any por API solo lee sus movimientos | ✅ |
| H02 Any no puede editar un producto de Even (0 filas) | ✅ |
| H03 Any no puede crear productos a nombre de Even | ✅ |
| H04 Any no puede cambiar el dueño de su producto | ✅ |
| H05 Any no puede editar el stock directamente | ✅ |
| H06 Any no puede mover inventario de Even | ✅ |
| H07 Salida con stock 0: rechazada (sin negativos) | ✅ |
| H08 Historial de solo lectura: no se edita ni se borra | ✅ |
| H09 Storage: Any no puede subir a la carpeta de Even | ✅ |
| H10 Storage: el público no puede subir | ✅ |
| H11 Storage: rechaza GIF | ✅ |
| H12 Any no puede registrar una foto con la ruta de otro vendedor | ✅ |
| H13 Any no puede borrar fotos de Even | ✅ |
| H14 Any no puede cambiar la foto principal de Even | ✅ |
| H15 Público: sin acceso a products ni product_images (costo y stock exacto privados) | ✅ |
| H16 Público: sin acceso al historial de inventario | ✅ |
| H17 Even no ve productos de Any | ✅ |
| A01 Daniel ve todos los productos con columna Vendedor | ✅ |
| A02 Filtro por vendedor | ✅ |
| A03 Admin debe elegir el vendedor | ✅ |
| A04 Admin crea un producto para Even (stock 0, sin movimiento inicial) | ✅ |
| A05 Ficha muestra "Vendedor: Even…" y "Agotado" | ✅ |
| A06 Movimiento del admin: vendedor Even, responsable Daniel | ✅ |
| A07 Admin sube foto a un producto de Even (ruta del dueño) | ✅ |
| A08 Admin administra fotos de un producto de Any | ✅ |
| A09 Admin ve el historial de todos con vendedor y responsable | ✅ |
| M01 Lista de productos en celular sin desbordes | ✅ |
| M02 Ficha del producto (fotos, datos, inventario) en celular sin desbordes | ✅ |
| M03 Ventana de movimiento en celular | ✅ |
| M04 Formulario nuevo producto en celular | ✅ |
| P01 Producto agotado no se muestra al público | ✅ |
| Z01 Sin errores de consola | ✅ |

## 3. Regresión (réplica local, 8-dic-2026)

| Conjunto | Resultado |
|---|---|
| Fase 5 · SQL `02_pruebas_fase5.sql` | ✅ 40 de 40 |
| Fase 5 · navegador y API | ✅ 48 de 48 |
| Fase 4 · navegador (catálogo, portada, panel) | ✅ 72 de 72 |
| Fase 3 · navegador (acceso y perfiles) | ✅ 42 de 42 |
| `npm run lint` (oxlint) | ✅ sin avisos |
| `npm run build` | ✅ |

## 4. Pendiente con tus cuentas reales (producción)

Marca cada una cuando la compruebes.

1. [ ] SQL Editor: ejecutar `supabase/auditoria/04_aplicar_fase6_productos.sql`. La consulta final debe dar 7 filas con `ok = true`.
2. [ ] SQL Editor: ejecutar `supabase/tests/03_pruebas_fase6.sql`. Debe terminar con `RESUMEN: 52 OK` (no deja datos).
3. [ ] Any crea un producto con stock inicial, sube 2 fotos, cambia la principal y lo ve en el catálogo.
4. [ ] Any intenta abrir en el navegador la dirección de un producto de Even (`/panel/productos/<id>`): debe ver «Producto no encontrado».
5. [ ] Any registra una entrada, una salida (con motivo) y una corrección; el historial muestra responsable y motivo.
6. [ ] Daniel crea un producto para Even y le sube una foto; en Storage la foto queda en la carpeta de Even.
7. [ ] Desactivar un producto: desaparece del catálogo y vuelve al publicarlo.
8. [ ] En el celular: lista, ficha del producto y ventana de movimiento se ven bien.
