# Pruebas · Fase 5 (categorías dinámicas)

Fecha: 7-dic-2026. Todas las pruebas de las secciones 1 y 2 se **ejecutaron de verdad** en una réplica local
de tu base (las 12 migraciones, Supabase Auth real en contenedor y cuentas de prueba con los mismos roles:
Daniel admin, Any y Even vendedoras). **No se ejecutaron en producción.** La sección 3 es lo que falta comprobar
con tus cuentas reales.

## 1. Pruebas SQL de permisos e integridad · `supabase/tests/02_pruebas_fase5.sql`

### Resultado en la réplica: 40 de 40 OK

Usa los perfiles reales de Daniel, Any y Even y **revierte todo al terminar** (no deja la categoría,
el producto ni la venta de prueba). Prefijos: A estructura, B admin, C integridad, D vendedoras,
E público, F reactivar.

| Prueba | Resultado |
|---|---|
| A01 Las 3 restricciones de formato existen y están validadas | ✅ |
| A02 Existe la política de lectura de categorías propias (P5-02) | ✅ |
| A03 Existe el trigger que impide categorías inactivas en productos (P5-03) | ✅ |
| A04 Nadie de la app (anon ni authenticated) tiene permiso DELETE sobre categories | ✅ |
| A05 products.category_id tiene ON DELETE RESTRICT | ✅ |
| A06 Las categorías actuales cumplen el formato | ✅ |
| A07 Existen las 3 cuentas (Daniel admin, Any y Even vendedoras) | ✅ |
| B01 Daniel crea una categoría | ✅ |
| B02 Daniel edita la categoría | ✅ |
| B03 Nombre vacío (solo espacios) rechazado | ✅ |
| B04 Nombre con espacios al inicio o dobles rechazado | ✅ |
| B05 Nombre de 1 o de 61 caracteres rechazado | ✅ |
| B06 Nombre duplicado con otras mayúsculas rechazado | ✅ |
| B07 Descripción de más de 300 caracteres rechazada | ✅ |
| B08 Icono con formato inválido rechazado | ✅ |
| B09 Any crea un producto en la categoría y registra una venta | ✅ |
| B10 Daniel desactiva la categoría | ✅ |
| B11 Daniel sigue viendo la categoría inactiva | ✅ |
| B12 Daniel no puede borrar físicamente la categoría | ✅ |
| C01 El producto sigue existiendo con su categoría | ✅ |
| C02 La venta y su detalle siguen intactos | ✅ |
| C03 Los movimientos de inventario del producto siguen intactos | ✅ |
| C04 Ni siquiera postgres puede borrar la categoría con productos (ON DELETE RESTRICT) | ✅ |
| D01 Any ve las categorías activas | ✅ |
| D02 Any ve la categoría inactiva que usa su producto (P5-02) | ✅ |
| D03 Any no ve otras categorías inactivas | ✅ |
| D04 Any no puede crear categorías | ✅ |
| D05 Any no puede editar ni reactivar una categoría (0 filas) | ✅ |
| D06 Any no puede borrar categorías | ✅ |
| D07 Any no puede crear un producto en una categoría inactiva (P5-03) | ✅ |
| D08 Any puede editar otros datos de su producto sin cambiar la categoría inactiva | ✅ |
| D09 Any puede pasar su producto a una categoría activa | ✅ |
| D10 Any no puede volver a ponerle la categoría inactiva | ✅ |
| D11 Even ve las categorías activas y no la inactiva de prueba | ✅ |
| D12 Even no puede editar categorías (0 filas) | ✅ |
| E01 El público ve las categorías activas | ✅ |
| E02 El público no ve la categoría inactiva | ✅ |
| E03 El público no puede crear categorías | ✅ |
| F01 Daniel reactiva la categoría | ✅ |
| F02 Reactivada, el público vuelve a verla | ✅ |

## 2. Pruebas de navegador y API · interfaz completa

### Resultado en la réplica: 48 de 48 OK, sin errores en la consola

Prefijos: P público, A Daniel (admin), S vendedoras (Any y Even), M celular (360 y 390 px).

| Id | Prueba | Resultado |
|---|---|---|
| P01 | Menú público "Categorías" con las 3 activas (sin la inactiva Ropa) | ✅ |
| P02 | Navegar por categoría: solo productos de Joyería | ✅ |
| P03 | Menú se cierra al navegar | ✅ |
| P04 | Enlace a categoría inactiva: "Categoría no disponible", sin productos | ✅ |
| P05 | Filtros del catálogo: categorías activas de la base | ✅ |
| P06 | API pública: solo activas | ✅ |
| P07 | API pública: no puede crear categorías | ✅ |
| A01 | Menú del panel lleva a "Gestión de categorías" | ✅ |
| A02 | Lista todas (activas e inactivas): 4 filas, resumen 3 activas · 1 inactiva | ✅ |
| A03 | Filtro por estado: Inactivas muestra solo Ropa | ✅ |
| A04 | Buscador (sin tildes): "joyeria" encuentra Joyería | ✅ |
| A05 | Nombre obligatorio | ✅ |
| A06 | Duplicado (mayúsculas y espacios) bloqueado | ✅ |
| A07 | Nombre que solo cambia en tildes: aviso | ✅ |
| A08 | Nombre de 1 carácter bloqueado | ✅ |
| A09 | Descripción de más de 300 bloqueada | ✅ |
| A10 | Crear categoría (nombre normalizado, icono guardado) con aviso de éxito | ✅ |
| A11 | La nueva aparece en la lista | ✅ |
| A12 | La nueva categoría aparece en el menú de la tienda | ✅ |
| A13 | La nueva categoría aparece en la portada | ✅ |
| A14 | Categoría sin productos: estado vacío amigable | ✅ |
| A15 | Editar: el formulario trae los datos actuales | ✅ |
| A16 | Editar categoría: guardado y visible en la tabla | ✅ |
| A17 | Sin recargar la página, el menú ya incluye la categoría nueva | ✅ |
| A18 | Confirmación antes de desactivar, indica cuántos productos se ocultan | ✅ |
| A19 | Cancelar no cambia nada | ✅ |
| A20 | Desactivar: estado Inactiva en la tabla | ✅ |
| A21 | Integridad: productos, stock, ventas y movimientos intactos | ✅ |
| A22 | Sus productos ya no salen en el catálogo público | ✅ |
| A23 | En el panel del admin los productos siguen, con "(inactiva)" | ✅ |
| A24 | Ni el admin puede borrar físicamente la categoría (API) | ✅ |
| S01 | Any no ve "Categorías" en el menú del panel | ✅ |
| S02 | Any no puede entrar a /admin/categorias | ✅ |
| S03 | Any ve sus productos con la categoría inactiva por nombre (P5-02) | ✅ |
| S04 | Selector de categoría (para productos): solo activas, sin Bolsos ni Ropa | ✅ |
| S05 | Se puede seleccionar una categoría activa | ✅ |
| S06 | Any (API) ve activas + la inactiva que usan sus productos, no Ropa | ✅ |
| S07 | Any no puede crear categorías (API) | ✅ |
| S08 | Any no puede reactivar/editar categorías (API: 0 filas) | ✅ |
| S09 | Any no puede borrar categorías (API) | ✅ |
| S10 | Any no puede poner una categoría inactiva a su producto (API, P5-03) | ✅ |
| S11 | Even ve solo categorías activas | ✅ |
| S12 | Even no puede editar categorías (API: 0 filas) | ✅ |
| A25 | Reactivar: vuelve a la tienda con sus productos | ✅ |
| M01 | Celular: "Categorías" se despliega dentro del menú | ✅ |
| M02 | Celular: sin desbordamiento con el menú abierto | ✅ |
| M03 | Celular: gestión de categorías sin desbordamiento | ✅ |
| M04 | Celular: formulario sin desbordamiento | ✅ |

### Regresión
| Suite | Resultado |
|---|---|
| Interfaz de la Fase 4 (`PRUEBAS_FASE_4.md`) | ✅ 72 de 72 |
| Acceso de la Fase 3 (login, roles, rutas, perfil) | ✅ 42 de 42 |
| `npm run lint` y `npm run build` | ✅ sin advertencias |

Nota sobre `01_pruebas_fase2.sql`: en la réplica con datos de prueba de la Fase 4, 2 de sus 83 pruebas fallan
(«10 Tras el intento fallido…» y «C01 Any cierra el mes pasado…»). Fallan igual **sin** la migración de la
Fase 5. La causa es que esas pruebas cuentan las ventas de Any y suponen tablas vacías. Si en producción ya
hay ventas reales, esas 2 pueden fallar por la misma razón. No indica un problema.

## 3. Lo que falta comprobar en producción (lo haces tú)

| # | Paso | Resultado esperado | Hecho |
|---|---|---|---|
| 1 | SQL Editor: pegar y ejecutar `supabase/auditoria/03_aplicar_fase5_categorias.sql` | Al final, 5 filas con `ok = true` | ☐ |
| 2 | SQL Editor: pegar y ejecutar `supabase/tests/02_pruebas_fase5.sql` | Fila 0: «40 OK, 0 fallidas» (no deja datos) | ☐ |
| 3 | `npm run dev`, entrar como Daniel → Panel → **Categorías** | Ves tus 3 categorías con su número de productos | ☐ |
| 4 | Editar la descripción de una categoría, guardar y volver a dejarla como estaba | Aviso verde; el cambio se ve en la tabla | ☐ |
| 5 | Desactivar una categoría y reactivarla enseguida | Pide confirmación; mientras está inactiva no sale en el menú «Categorías» de la tienda | ☐ |
| 6 | Entrar como Any y como Even | No ven «Categorías» en su panel; `/admin/categorias` los lleva a «Acceso denegado» | ☐ |
| 7 | Ventana de incógnito: menú «Categorías» de la tienda | Solo las activas; al elegir una, el catálogo muestra solo sus productos | ☐ |

Crear una categoría nueva solo si es una que de verdad vas a usar: **no se puede borrar**, solo desactivar.
