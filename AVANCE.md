# AVANCE.md · Registro de avance de ANNYS

## Estado general

| Fase | Nombre | Estado |
|---|---|---|
| 1 | Arquitectura, identidad visual y configuración inicial | ✅ Confirmada |
| 2 | Base de datos y backend (Supabase) | ✅ Confirmada (aplicada en producción, 83/83 pruebas) |
| 3 | Autenticación y gestión de usuarios | ✅ Aprobada (pruebas 6 y 7 con cuentas reales sin confirmar) |
| 4 | Interfaz y experiencia de usuario (UI/UX) | ✅ Aprobada (7-dic-2026) |
| 5 | Gestión de categorías dinámicas | ✅ Aprobada |
| 6 | Productos, fotos e inventario | ✅ Aprobada |
| 7 | Catálogo público, detalle y WhatsApp | ✅ Aprobada |
| 8 | Ventas, pagos e inventario | ✅ Aprobada (aplicada en producción) |
| 9 | Reportes, rentabilidad y cierres mensuales | ✅ Aplicada en producción |
| 10 | ANNYS AI | ⏸️ Implementada y apagada por decisión (9-dic-2026) |
| 11 | Publicación web y despliegue en Vercel | ✅ Publicada en Vercel (Hobby) y probada en producción por el equipo (9-dic-2026) |
| 12 | Aplicación instalable (PWA) | 🔧 Implementada y probada en réplica; falta publicar y probar en un Android real |

## Fase 1 · Arquitectura, identidad visual y configuración inicial

**Fecha:** 6 de diciembre de 2026 · **Estado:** confirmada por el equipo.

### Realizado
- Análisis del logo original y medición de sus colores sobre el archivo.
- Guía de identidad visual (BRAND.md) con paleta HEX, contraste verificado, tipografías, botones, tarjetas, formularios y diseño adaptable.
- Arquitectura documentada (ARQUITECTURA.md), incluido el modelo de datos preliminar y la estrategia de RLS.
- Requerimientos funcionales y no funcionales (REQUERIMIENTOS.md).
- Proyecto React + Vite creado con la estructura modular de carpetas.
- React Router configurado con `PublicLayout`, página de inicio, guía de estilo (`/guia-de-estilo`) y página 404.
- Componentes base: `Logo`, `Header` (menú móvil), `Footer`, `Button`, `FormField`, `ProductCard`.
- Utilidades: `crearEnlaceWhatsApp`, `formatearPrecio`; hook `useMediaQuery`.
- Logo integrado como recurso oficial (`src/assets/brand/`) e íconos/favicons generados (`public/icons/`).
- `.env.example`, `vercel.json` (rutas SPA), `.gitignore`, `.editorconfig`, `.gitattributes`.
- Repositorio preparado para Git (`.gitignore`, `.gitattributes`); el commit inicial lo hace el equipo con su identidad de Git.

### Verificado
- `npm run build` compila sin errores.
- `npm run lint` (oxlint) sin advertencias.
- Página de inicio y guía de estilo revisadas en navegador (capturas en escritorio 1280 px y móvil 390 px).
- Pendiente: que el equipo lo compruebe en su computadora con `npm install` y `npm run dev`.

### Decisiones técnicas
| Decisión | Motivo |
|---|---|
| Vite 8 + React 19 + React Router 7 | Versiones estables actuales al iniciar el proyecto. |
| Node.js 20.19+ o 22.12+ | Requisito de Vite 8. |
| Botón principal en rosa profundo `#B0306E` | El rosa pastel con letras blancas no cumple contraste (1.52:1). |
| Verde WhatsApp `#0E7A3E` | El verde oficial con letras blancas no cumple contraste (1.98:1). |
| Poppins + Inter + Great Vibes con `@fontsource` | Fuentes locales: sirven sin conexión en Capacitor. |
| Costo de adquisición en tabla separada | RLS filtra filas, no columnas. |
| Eslogan en textos: "Tu bazar online" (sin tilde) | Decisión del equipo; el logo se mantiene intacto. |
| Se usa el logo JPEG con fondo blanco | No hay PNG/SVG por ahora; se muestra dentro de un círculo blanco. |
| Sin `@supabase/supabase-js` todavía | Se instala en la fase de Supabase para no agregar dependencias sin uso. |

### Pendientes
- Subir el repositorio a GitHub (lo hace el equipo con su cuenta).
- Conseguir el logo en PNG transparente o SVG (opcional, mejora la app Android).
- Revisión y confirmación de esta fase por parte del equipo.

### Próximos pasos
- Fase 2 (ver abajo).

## Fase 2 · Base de datos y backend

**Fecha:** 6 de diciembre de 2026 (diseño inicial) · **Actualizada:** 7 de diciembre de 2026 (auditoría y corrección)

### Qué cambió el 7 de diciembre
La base de producción ya existía (creada desde el SQL Editor) con una estructura distinta a mi
diseño inicial. Siguiendo el prompt de actualización:

1. **Inspección sin cambios** con `supabase/auditoria/01_inspeccion_solo_lectura.sql`.
2. **Informe** `AUDITORIA_FASE_2.md` con 19 problemas (P01–P19).
3. **Autorización** de las correcciones P01–P16 y P18.
4. **Migraciones incrementales** (no se recrea ni borra nada):
   - `20261207090000_linea_base_estructura_existente.sql`: documenta la base real (ya aplicada).
   - 9 migraciones `20261207100000` … `20261207100800` con las correcciones.
   - Paquete único para el SQL Editor: `supabase/auditoria/02_aplicar_correcciones_fase2.sql`.
   - Mi diseño inicial (12 migraciones, seed y pruebas) se movió a `supabase/_archivo/diseno_inicial_no_aplicado/`.
5. **Pruebas** `supabase/tests/01_pruebas_fase2.sql`: 83 pruebas que cubren las 12 pedidas y se revierten solas.
6. **Documentación** actualizada: este archivo, `ARQUITECTURA.md`, `REQUERIMIENTOS.md`,
   `supabase/README.md`, `supabase/ERD.md`, `supabase/seed.sql` y `AUDITORIA_FASE_2.md`.
7. **React**: `categoriesService` y `catalogService` usan las columnas reales (sin `slug`);
   `/diagnostico` comprueba también contactos y costos.

### Ejecutado (en una copia local de tu base, no en producción)
Copia hecha con la imagen oficial `supabase/postgres` 17.6, la línea base y los 3 perfiles reales
(mismos UUID y roles; sin contraseñas).

| Prueba | Resultado |
|---|---|
| Línea base reproduce la estructura inspeccionada (columnas, índices, RLS, políticas, permisos) | ✅ |
| Las 9 migraciones aplican sin errores, y una segunda vez sin duplicar nada | ✅ |
| Script SQL de pruebas (las 12 pedidas + cierre, inactivos, imágenes) | ✅ 83 de 83 |
| Las pruebas detectan fallos (se reabrió a propósito el UPDATE de stock y se quitó la política de usuario activo) | ✅ 6 pruebas fallaron como debían |
| Peticiones HTTP reales vía PostgREST con JWT de Any y Even y como anónimo | ✅ 15 de 15 |
| `npm run build` y `npm run lint` | ✅ |

Limitaciones: Storage se simuló con tablas mínimas (no se subió un archivo real); la página
`/diagnostico` no se abrió contra la API después de este cambio.

### Verificado en producción (7-dic-2026, por el equipo)
| Prueba | Resultado |
|---|---|
| `02_aplicar_correcciones_fase2.sql` aplicado | ✅ |
| `01_pruebas_fase2.sql` en el SQL Editor | ✅ `RESUMEN: 83 OK, 0 fallidas, 0 omitidas (de 83)` |
| `/diagnostico` con `.env.local` real | ✅ Todo correcto: 3 categorías, catálogo (0 productos), 3 contactos, costos y 7 tablas privadas protegidas |

Queda para la fase de productos: subir una imagen real al bucket.

### Pendiente original (ya ejecutado, se deja como referencia)
- Aplicar `supabase/auditoria/02_aplicar_correcciones_fase2.sql` en el SQL Editor.
- Ejecutar `supabase/tests/01_pruebas_fase2.sql`: debe decir `83 OK, 0 fallidas, 0 omitidas`.
- P17: cargar los números de WhatsApp (paso B de `seed.sql`).
- P19: apagar "Allow new users to sign up" en Authentication.
- `npm install`, crear `.env.local` y abrir `/diagnostico`.

### Decisiones técnicas
| Decisión | Motivo |
|---|---|
| Conservar la estructura real (nombres, CHECK en lugar de enums, FKs `RESTRICT`) | Regla del proyecto: no recrear ni renombrar lo existente |
| Línea base + migraciones incrementales | Evita que un `db push` intente recrear tablas; queda todo documentado en el repositorio |
| Políticas restrictivas en lugar de reemplazar las existentes | Se suman a las 17 políticas actuales sin tocarlas |
| `create_sale` / `return_sale` / `adjust_inventory` | Venta, detalle, stock y movimientos en una sola transacción |
| Retirar INSERT/UPDATE directos en `sales` y `sale_items` y UPDATE de `stock` | Que nadie pueda falsear costos, totales o existencias |
| `adjustment` recibe el stock contado | Coincide con cómo se hace un conteo físico |
| Usuarios nuevos inactivos | Nadie entra hasta que el admin lo active |
| Zona horaria `America/Guayaquil` | Agrupa ventas y gastos por mes según la hora de Ecuador |
| Meses cerrados bloqueados | Un cierre no cambia después |
| Se mantuvo la lectura pública por columnas de `products` | Así estaba; quitarla podría romper algo existente. La app usa `catalog_products` |

### Próximos pasos
- Fase 2 confirmada por el equipo (7-dic-2026).
- Fase 3: autenticación y gestión de usuarios (inicio de sesión, rutas protegidas, panel del admin para activar vendedores y editar WhatsApp).

## Fase 3 · Autenticación, gestión de usuarios y control de acceso

**Fecha:** 7 de diciembre de 2026

### Etapas
1. Inspección del proyecto y de la conexión (sin cambios).
2. Diagnóstico y 3. propuesta: `DIAGNOSTICO_FASE_3.md`.
4. Autorización: implementación completa con P3-01.
5. Implementación (detalle en `DOCUMENTACION_AUTENTICACION.md`):
   - `AuthContext` + `useAuth`, servicios `authService`, `profileService`, `dashboardService`.
   - `ProtectedRoute` por sesión, perfil activo y rol.
   - Pantallas: login, recuperar y restablecer contraseña, acceso denegado, cuenta inactiva.
   - `PanelLayout` responsive (menú lateral; cajón en móvil) con usuario, rol y cerrar sesión.
   - Paneles `/admin` y `/seller` con resumen del mes (datos reales filtrados por RLS) y accesos a los
     módulos de las próximas fases; `/perfil` con edición de nombre, teléfono y WhatsApp y cambio de contraseña.
   - Cabecera pública con "Ingresar" / "Mi panel".
   - Las páginas privadas se cargan solo al iniciar sesión; Supabase y React van en archivos aparte
     (se eliminó la advertencia de tamaño del build).
   - P3-01: migración `20261207110000_validar_telefonos.sql` (teléfono y WhatsApp solo dígitos, 8–15).
6. Pruebas: `PRUEBAS_FASE_3.md`.
7. Documentación: este archivo, `ARQUITECTURA.md`, `REQUERIMIENTOS.md`,
   `DOCUMENTACION_AUTENTICACION.md`, `PRUEBAS_FASE_3.md`.

### Ejecutado (local, con Supabase Auth real en contenedor y cuentas de prueba)
| Prueba | Resultado |
|---|---|
| Flujos en navegador (Daniel, Any, Even, inactivo; escritorio y móvil) | ✅ 44 de 44 |
| Pruebas SQL de la Fase 2 tras P3-01 | ✅ 83 de 83 |
| `npm run lint`, `npm run build` | ✅ sin advertencias |

### Pendiente (lo haces tú)
- Ejecutar `supabase/migrations/20261207110000_validar_telefonos.sql` en el SQL Editor.
- Añadir `http://localhost:5173/restablecer-password` en Redirect URLs.
- Pruebas 1–7 con las cuentas reales (lista en `PRUEBAS_FASE_3.md`, sección 2).
- Decidir el SMTP propio para que el correo de recuperación llegue a Any y Even.

### Decisiones técnicas
| Decisión | Motivo |
|---|---|
| Rol leído de `profiles` en cada carga | No se confía en datos del navegador |
| Sin lecturas a Supabase dentro de `onAuthStateChange` | Evita el bloqueo conocido de supabase-js |
| Pantalla de carga mientras se comprueba la sesión | Evita mostrar el login un instante al recargar |
| `/seller` también para admin ("Mi tienda") | Daniel también vende tecnología |
| "Acceso denegado" visible (no redirección silenciosa) | El vendedor entiende por qué no entra |
| Recuperación con mismo mensaje exista o no el correo | No revela qué correos tienen cuenta |
| Tras restablecer, se cierra sesión y se pide entrar con la nueva | Confirma que la nueva contraseña funciona |
| Cambio de contraseña también en Mi perfil | Útil mientras no haya SMTP propio |

### Próximos pasos
- Fase 3 aprobada por el equipo el 7-dic-2026 al enviar el prompt de la Fase 4.

## Fase 4 · Interfaz y experiencia de usuario (UI/UX)

**Fecha:** 7 de diciembre de 2026 · **Alcance aprobado:** opción A (diseño + módulos del panel en solo lectura).

### Etapas
1. Diagnóstico y 2. propuesta visual: `DIAGNOSTICO_FASE_4.md` (problemas D4-01 a D4-10).
3. Aprobación: opción A.
4. Implementación (detalle en `DOCUMENTACION_UI_UX.md` y `COMPONENTES.md`):
   - Tokens nuevos (superficies, fondos de estado, capas, alto táctil); la paleta de marca no cambió.
   - Componentes: Badge, Alert, EmptyState/ErrorState/LoadingState/Skeleton, Modal, ConfirmDialog, Toast,
     DataTable, StatCard, PageHeader, SearchBar; Button ampliado (tamaños, cargando, enlace interno).
   - Público: portada nueva con categorías reales, destacados y recién llegados; `/catalogo` con búsqueda,
     categorías, vendedor y orden en la URL; `/producto/:id` con galería, WhatsApp con mensaje y enlace,
     copiar enlace y relacionados. Agotados e inactivos ocultos. Guía de estilo fuera del menú.
   - Panel: menú lateral agrupado por rol, barra inferior en celulares, resumen de Daniel (indicadores,
     comparación por vendedor, stock bajo, actividad, ANNYS AI próximamente) y de vendedores (avisos).
   - Módulos de solo lectura: productos, inventario, ventas, gastos, informes (estado de resultados,
     imprimir, cierres) y equipo.
   - `dashboardService.js` reemplazado por `panelService.js`; `Alert` movido a `components/ui/`.
5. Pruebas: `PRUEBAS_FASE_4.md`.
6. Documentación: este archivo, `ARQUITECTURA.md`, `REQUERIMIENTOS.md`, `BRAND.md`, `DOCUMENTACION_UI_UX.md`,
   `COMPONENTES.md`, `PRUEBAS_FASE_4.md`.

Sin cambios en la base de datos ni en RLS.

### Ejecutado (réplica local con datos de prueba)
| Prueba | Resultado |
|---|---|
| Pruebas nuevas de interfaz (público, admin, vendedora, celular) | ✅ 72 de 72 |
| Regresión de la Fase 3 | ✅ 42 de 42 |
| `npm run lint`, `npm run build` | ✅ sin advertencias |

### Pendiente (lo haces tú)
- Revisar la interfaz con tus cuentas reales (lista corta en `PRUEBAS_FASE_4.md`, sección 2), sin modificar datos.
- Que Even y cualquier vendedor sin WhatsApp lo agreguen en Mi perfil (sin él no reciben consultas).

### Próximos pasos
- Fase 4 aprobada por el equipo el 7-dic-2026 (con el ajuste de portada: productos primero, texto al final).

## Fase 5 · Gestión de categorías dinámicas

Fecha: 7-dic-2026. Diagnóstico en `DIAGNOSTICO_FASE_5.md`, aprobado completo ("Aprobar todo").

### Realizado
- Migración incremental `20261207120000_categorias_fase5.sql` (P5-01 a P5-03). No borra datos ni debilita políticas:
  - P5-01: restricciones de formato (nombre de 2 a 60 caracteres sin espacios sobrantes; descripción hasta 300; icono en minúsculas).
  - P5-02: cada vendedora puede **leer** las categorías inactivas que usan sus propios productos.
  - P5-03: un trigger impide asignar una categoría inactiva al crear un producto o al cambiarle la categoría.
- Pantalla `/admin/categorias` «Gestión de categorías» (solo admin): crear, editar, activar y desactivar con confirmación, buscador y filtro por estado.
- Menú «Categorías» en la tienda (escritorio y celular); la portada y los filtros comparten las categorías activas (`CategoriasContext`) y se actualizan sin recargar.
- `CategorySelect` listo para el formulario de productos de la Fase 6.
- Las categorías no se borran (nadie tiene permiso DELETE): se desactivan.

### Ejecutado (réplica local)
| Prueba | Resultado |
|---|---|
| Pruebas SQL `supabase/tests/02_pruebas_fase5.sql` | ✅ 40 de 40 |
| Pruebas de navegador y API de la Fase 5 | ✅ 48 de 48 |
| Regresión Fase 4 (interfaz) | ✅ 72 de 72 |
| Regresión Fase 3 (acceso) | ✅ 42 de 42 |
| Lint y build | ✅ sin advertencias |

### Pendiente (lo haces tú)
- Aplicar `supabase/auditoria/03_aplicar_fase5_categorias.sql` en el SQL Editor y luego correr `supabase/tests/02_pruebas_fase5.sql`.
- Revisar con tus cuentas la lista de `PRUEBAS_FASE_5.md`, sección 3.

### Estado
- ✅ Aprobada el 8-dic-2026 (pediste continuar con la Fase 6). Falta confirmar si ya aplicaste `03_aplicar_fase5_categorias.sql` en producción.

## Fase 6 · Productos, fotos e inventario

Fecha: 8-dic-2026. Diagnóstico en `DIAGNOSTICO_FASE_6.md`, aprobado completo ("Aprobar todo": sin SKU, sin borrado físico, el admin crea productos para cualquier vendedor).

### Realizado
- Migración incremental `20261208090000_productos_inventario_fase6.sql` (P6-01 a P6-06). No borra datos ni debilita políticas:
  - P6-01: el público ya no lee `products` ni `product_images` directamente (solo las vistas del catálogo): el stock exacto y el costo quedan privados.
  - P6-02: cada movimiento guarda el **responsable** (`created_by`), puesto por la base.
  - P6-03: la ruta de cada foto debe ser `{vendedor}/{producto}/archivo`; máximo 8 fotos por producto.
  - P6-04: elegir foto principal y reordenar en un solo paso (`set_primary_product_image`, `reorder_product_images`).
  - P6-05: salida y corrección exigen motivo.
  - P6-06: nombre de 2 a 150 caracteres sin espacios sobrantes; descripción hasta 2000.
- Panel: crear y editar productos (`/panel/productos/nuevo`, `/panel/productos/:id`), fotos (subir, principal, ordenar, eliminar), movimientos de inventario con vista previa, historial con responsable y motivo, activar/desactivar con confirmación, filtros y orden, aviso de stock bajo y agotado.
- Documentación: `DOCUMENTACION_PRODUCTOS.md`, `DOCUMENTACION_INVENTARIO.md`, `DOCUMENTACION_STORAGE.md`, `PRUEBAS_FASE_6.md`.

### Ejecutado (réplica local)
| Prueba | Resultado |
|---|---|
| Pruebas SQL `supabase/tests/03_pruebas_fase6.sql` | ✅ 52 de 52 |
| Pruebas de navegador y API de la Fase 6 | ✅ 72 de 72 |
| Regresión Fase 5 (SQL y navegador) | ✅ 40 de 40 y 48 de 48 |
| Regresión Fase 4 (interfaz) | ✅ 72 de 72 |
| Regresión Fase 3 (acceso) | ✅ 42 de 42 |
| Lint y build | ✅ sin advertencias |

### Pendiente (lo haces tú)
- Si aún no lo hiciste: `supabase/auditoria/03_aplicar_fase5_categorias.sql`.
- Aplicar `supabase/auditoria/04_aplicar_fase6_productos.sql` en el SQL Editor (7 filas con `ok = true`) y luego correr `supabase/tests/03_pruebas_fase6.sql`.
- Revisar con tus cuentas la lista de `PRUEBAS_FASE_6.md`, sección 4.

### Estado
- ✅ Aprobada el 8-dic-2026: creaste un producto con fotos usando la cuenta de Daniel y confirmaste los SQL. Ese día también se borraron 6 archivos obsoletos de tu carpeta.

## Fase 7 · Catálogo público, detalle y WhatsApp

Fecha: 8-dic-2026. Diagnóstico en `DIAGNOSTICO_FASE_7.md`, aprobado completo ("Aprobar todo").

### Realizado
- **WhatsApp:** el número se normaliza al formato de Ecuador (`0991234567` → `593991234567`). Si no es válido, no se abre un enlace roto. El mensaje sigue el formato pedido (producto, precio, enlace). «Mi perfil» guarda el número ya en formato `593…`. Abrir WhatsApp no registra ventas.
- **Catálogo:** búsqueda por nombre y descripción; filtros de precio, disponibilidad y vendedor; orden por nombre; «Limpiar filtros»; filtros plegables en el celular; tarjeta con descripción breve y «Disponible/Agotado».
- **Agotados:** ocultos por defecto. Con «Incluir agotados» aparecen marcados y con «Preguntar por disponibilidad». Los inactivos siguen sin existir para el público.
- **Detalle:** agotado marcado, «Ver todos sus productos» del vendedor, «Compartir», metadatos y datos schema.org.
- **Portada:** sección «Nuestros vendedores».
- **Base (P7-07):** la vista `public_seller_contacts` solo muestra a vendedores con productos publicados y agrega sus categorías. Migración `20261208120000_catalogo_publico_fase7.sql`.
- **Vista previa al compartir:** `middleware.js` para Vercel, más `robots.txt` y metadatos.
- **Documentación:** `DOCUMENTACION_CATALOGO_PUBLICO.md`, `DOCUMENTACION_WHATSAPP.md`, `DOCUMENTACION_SEO.md`, `PRUEBAS_FASE_7.md`.

### Ejecutado (réplica local)
| Prueba | Resultado |
|---|---|
| Navegador, API, WhatsApp y seguridad de la Fase 7 | ✅ 63 de 63 |
| Simulación del middleware de vista previa | ✅ 12 de 12 |
| Regresión Fases 3 a 6 (navegador y SQL) | ✅ 42, 72, 48 + 40, 72 + 52 |
| Lint y build | ✅ |

### Estado
- Paquete 05 aplicado en producción (4 filas `ok = true`, 8-dic). Fase 7 aprobada al enviar el prompt de la Fase 8.
- Pendiente de tu lado: registrar el WhatsApp de Daniel en «Mi perfil».

## Fase 8 · Ventas, pagos e inventario

Fecha: 8-dic-2026. Diagnóstico en `DIAGNOSTICO_FASE_8.md`, aprobado completo ("Aprobar todo").

### Realizado
- **Base (migración `20261208140000_ventas_pagos_devoluciones_fase8.sql`):**
  - Tablas nuevas `sale_payments` (abonos y reembolsos), `sale_returns` y `sale_return_items` (devoluciones parciales y anulaciones).
  - Vista `sales_overview` (total neto y saldo).
  - Funciones `register_payment`, `void_payment`, `return_sale_items` y `cancel_sale`.
  - `create_sale` guarda el pago inicial en el historial; `return_sale` usa la lógica nueva.
  - `close_month` resta devoluciones parciales.
  - Se quitó el permiso de editar `amount_paid` directamente.
  - No se borró nada.
- **Pantallas:** `/panel/ventas` (indicadores, filtros por fechas, estado, vendedor y búsqueda), `/panel/ventas/nueva` y `/panel/ventas/:id` (pagos, devoluciones, anulación, anulación de pagos).
- **Panel:** el resumen del mes usa el total neto; la actividad enlaza al detalle de cada venta; acceso directo «Nueva venta».
- **Documentación:** `DOCUMENTACION_VENTAS.md`, `DOCUMENTACION_PAGOS.md`, `DOCUMENTACION_INVENTARIO_VENTAS.md`, `PRUEBAS_FASE_8.md`.

### Ejecutado (réplica local)
| Prueba | Resultado |
|---|---|
| SQL de la Fase 8 | ✅ 65 de 65 |
| Concurrencia con dos sesiones (última unidad, doble devolución) | ✅ 2 de 2 |
| Navegador y HTTP de la Fase 8 | ✅ 49 de 49 |
| Regresión Fases 3 a 7 | ✅ 42, 72, 48 + 40, 72 + 52, 63 + 12 |
| Regresión SQL Fase 2 | 81 de 83 (2 dependen de datos previos; igual que antes) |
| Lint y build | ✅ |

### Pendiente (lo haces tú)
- Aplicar `supabase/auditoria/06_aplicar_fase8_ventas.sql` (8 filas `ok = true`) y correr `supabase/tests/04_pruebas_fase8.sql` (65 OK).
- Revisar la lista de `PRUEBAS_FASE_8.md`, sección 4.

### Estado
- Aprobada (9-dic, al aprobar la Fase 9). En producción: paquete 06 aplicado y pruebas 64/65. La C06 fallaba por un error de la propia prueba, que tomaba un pago real de Even; ya está corregida.

## Fase 9 · Reportes, rentabilidad y cierres mensuales

Fecha: 9-dic-2026. Diagnóstico en `DIAGNOSTICO_FASE_9.md`, aprobado completo ("Aprobar todo", con formulario de gastos).

### Realizado
- **Base (migración `20261208160000_reportes_cierres_fase9.sql`, paquete `07_aplicar_fase9_reportes.sql`):**
  - P9-A: cobrar saldos de meses cerrados sin cambiar el cierre.
  - P9-B: cierre v2. El cobrado va por fecha de pago y el inventario es el de fin de mes. El snapshot guarda general, comercial, gastos, inventario y productos.
  - P9-C: inmutabilidad (trigger e índice único parcial), rectificación solo admin y vista previa.
  - P9-D: funciones de informe en SQL, sin límite de 1000 filas.
  - P9-E: categorías oficiales de gasto para gastos nuevos (los antiguos no se tocan; normalización opcional en `07b`).
  - No se borró nada ni se relajó ninguna política.
- **Pantallas:**
  - `/panel/informes`: periodos, 7 indicadores, gráfico, estado de resultados, gastos por categoría, CSV e impresión.
  - `/panel/informes/productos`: 7 vistas.
  - `/admin/informes/vendedores`.
  - `/panel/cierres` y `/panel/cierres/:id`: vista previa, cierre, detalle imprimible y rectificación.
  - `/panel/gastos`: alta, edición y borrado en meses abiertos.
  - Los paneles de inicio usan `report_summary`.
- **Documentación:** `DOCUMENTACION_REPORTES.md`, `DOCUMENTACION_FORMULAS_FINANCIERAS.md`, `DOCUMENTACION_CIERRES_MENSUALES.md`, `DOCUMENTACION_EXPORTACIONES.md`, `PRUEBAS_FASE_9.md`.

### Ejecutado (réplica local)
| Prueba | Resultado |
|---|---|
| SQL de la Fase 9 | ✅ 47 de 47 |
| Cierre simultáneo (dos sesiones) | ✅ Solo uno se guarda |
| Navegador y HTTP de la Fase 9 | ✅ 62 de 62 |
| Regresión SQL F8, F6, F5 | ✅ 65, 52, 40 |
| Regresión navegador F8, F7, F6, F5, F4, F3 | ✅ 49, 63, 72, 48, 72, 42 |
| Lint y build | ✅ |

### Pendiente (lo haces tú)
- Volver a correr `04_pruebas_fase8.sql` (65 OK).
- Aplicar `07_aplicar_fase9_reportes.sql` (8 filas ok) y correr `05_pruebas_fase9.sql` (47 OK).
- Revisar `PRUEBAS_FASE_9.md`, sección 4.

### Estado
- Implementada y entregada; pendiente de aplicar en producción.

## Fase 10 · ANNYS AI

Fecha: 9-dic-2026. Diagnóstico en `DIAGNOSTICO_FASE_10.md`. Proveedor elegido: **OpenAI GPT-6 Luna**. Lo demás según lo recomendado: chat sin guardar, despliegue desde el Dashboard, límites de la sección 3.3 y sin análisis profundo.

### Realizado
- **Base (migración `20261209090000_annys_ai_fase10.sql`, paquete `08_aplicar_fase10_ia.sql`):**
  - `ai_settings`: límites diarios, tope mensual e interruptor; solo el admin los cambia.
  - `ai_requests`: consumo (tokens, costo estimado, estado), sin textos.
  - `ai_insights`: alcance, periodo, proveedor, modelo, versión del prompt, pedido y autor; CHECK de tipo, textos y alcance (NOT VALID).
  - Funciones de servidor `ai_begin_request`, `ai_finish_request` y `ai_save_insights`, cerradas a la app. Más `ai_usage_today()` para la pantalla.
  - Los permisos de la app sobre `ai_insights` no cambian: leer y marcar leído o descartado.
- **Edge Function `supabase/functions/annys-ai/index.ts`:** sesión validada en el servidor, alcance desde el perfil, cifras con RLS, cuotas, OpenAI con salida JSON estricta, validación y verificación de cifras.
- **Pantalla `/panel/ia`:** resumen, cifras de SQL, recomendaciones, productos destacados, alertas de inventario (SQL), chat, historial, cuota y fecha de generación.
- **Documentación:** `DOCUMENTACION_ANNYS_AI.md`, `DOCUMENTACION_SEGURIDAD_IA.md`, `DOCUMENTACION_PROVEEDOR_IA.md` y `PRUEBAS_FASE_10.md`.

### Ejecutado (réplica local, proveedor simulado)
| Prueba | Resultado |
|---|---|
| SQL de la Fase 10 | ✅ 35 de 35 |
| HTTP y navegador de la Fase 10 | ✅ 70 de 70 |
| Regresión SQL F9, F8, F6, F5 | ✅ 47, 65, 52, 40 |
| Regresión navegador F9, F8, F7, F6, F5, F4, F3 | ✅ 62, 49, 63, 72, 48, 72, 42 |
| Lint, build y `deno check` | ✅ |

### Solo si decides activarla
- Paquete 08 (7 ok) y pruebas 06 (35 OK).
- Cuenta de OpenAI con límite de gasto; secretos en Supabase; desplegar `annys-ai` (pasos en `DOCUMENTACION_PROVEEDOR_IA.md`).
- Prueba con las 3 cuentas (`PRUEBAS_FASE_10.md`, sección 4). **Aún no se probó con OpenAI real.**

### Estado
- **Apagada por decisión del 9-dic-2026** ("Ocultarla con un interruptor"). `src/config/funciones.js` tiene `IA_ACTIVA = false`: no hay enlace en el menú y `/panel/ia` no existe.
- El código, la Edge Function y el SQL se conservan. **No se aplicó** `08_aplicar_fase10_ia.sql` en producción y no hace falta cuenta de OpenAI.
- Para reactivarla: `IA_ACTIVA = true` y seguir `DOCUMENTACION_PROVEEDOR_IA.md` (paquete 08, pruebas 06, secretos y despliegue).

## Fase 11 · Publicación web, configuración de producción y despliegue en Vercel

**Fecha:** 9 de diciembre de 2026 · **Estado:** código y documentación listos; falta que el equipo suba a GitHub,
despliegue en Vercel y haga las pruebas reales.

### Diagnóstico
`DIAGNOSTICO_FASE_11.md` (P11-01…P11-11). Aprobado "Aprobar todo, Vercel Hobby". Decisiones: repositorio privado en
la cuenta `danycrak`, publicar sin SMTP propio por ahora, la IA sigue apagada.

### Realizado
- **P11-01** `middleware.js`: lee siempre `process.env`. Antes, Vercel pasaba `context` como segundo argumento y la vista previa de productos en WhatsApp/Facebook nunca se generaba.
- **P11-07** `/diagnostico` y `/guia-de-estilo` solo existen con `npm run dev`; en el build ni se incluyen.
- **P11-08** `vercel.json`: preset Vite, `npm run build`, salida `dist`, regla SPA, cabeceras de seguridad y caché larga de `/assets/*`.
- **P11-09** `.gitignore` ampliado (credenciales, temporales de Supabase CLI).
- Documentos: `DOCUMENTACION_DESPLIEGUE.md`, `DOCUMENTACION_VARIABLES_ENTORNO.md`, `DOCUMENTACION_PRODUCCION_SUPABASE.md`, `CHECKLIST_PUBLICACION.md`, `PRUEBAS_PRODUCCION.md`.
- Sin cambios en la base de datos, RLS ni Storage.

### Ejecutado (réplica local)
| Prueba | Resultado |
|---|---|
| Lint, build, `npm audit` | ✅ 0 avisos, 0 vulnerabilidades |
| Build de producción en navegador | ✅ 24/24 |
| Middleware de vista previa | ✅ 13/13 |
| Regresión navegador F9–F3 | ✅ 62, 49, 63, 72, 48, 72, 42 |

### Pendiente (equipo)
1. Subir a GitHub y desplegar en Vercel (`DOCUMENTACION_DESPLIEGUE.md` §2–5).
2. Site URL y Redirect URLs en Supabase (`DOCUMENTACION_PRODUCCION_SUPABASE.md`).
3. Pruebas reales `PRUEBAS_PRODUCCION.md` y `CHECKLIST_PUBLICACION.md`.
4. Antes de anunciar la tienda: Vercel Pro; más adelante SMTP propio y dominio.

### Cierre (9-dic-2026)
El equipo subió el proyecto a GitHub (`danycrak`), lo publicó en Vercel y confirmó en producción: inicio de sesión
con los usuarios, subida de imágenes y edición funcionan. Pendiente: pasar a Vercel Pro antes de anunciar la tienda.

## Fase 12 · Aplicación instalable (PWA)

**Fecha:** 9 de diciembre de 2026 · **Estado:** implementada; falta `git push` y la prueba en un celular real.

### Decisión
`DIAGNOSTICO_FASE_12.md`: no hace falta app de Google Play por ahora; PWA instalable. Aprobado "Aprobar todo"
(P12-01…P12-08).

### Realizado
- Manifiesto con accesos directos (Catálogo, Mis productos, Nueva venta) e íconos maskable generados del logo.
- Service worker escrito a mano (`public/sw.js`), sin dependencias nuevas: guarda solo los archivos de la app y las fotos públicas; **nunca** la API de Supabase ni datos privados.
- Aviso "Hay una versión nueva · Actualizar", aviso "Sin conexión", botón "Instalar app" (Android, computadora e instrucciones para iPhone), recarga automática si una pantalla falla por versión vieja.
- `vercel.json`: `sw.js` y manifiesto sin caché. `index.html`: manifiesto y metas de iPhone.
- Documentación: `DOCUMENTACION_PWA.md`, `PRUEBAS_FASE_12.md`.

### Ejecutado (réplica local)
| Prueba | Resultado |
|---|---|
| PWA (instalable, caché, sin conexión, actualización, iPhone) | ✅ 23/23 |
| Build de producción F11 y middleware | ✅ 24/24 y 13/13 |
| Regresión navegador F9–F3 | ✅ 62, 49, 63, 72, 48, 72, 42 |

### Pendiente (equipo)
`git add .`, `git commit`, `git push` y las pruebas A-01…A-10 de `PRUEBAS_FASE_12.md` en un Android.
