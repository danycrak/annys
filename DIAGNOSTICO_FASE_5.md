# Diagnóstico y propuesta · Fase 5 (categorías dinámicas)

Fecha: 7-dic-2026. Etapas 1 y 2. **No se modificó código, base de datos ni políticas RLS.**

## 1. Cómo se inspeccionó

- **Producción:** el resultado de tu inspección de solo lectura (`supabase/auditoria/resultado_inspeccion.json`), más las correcciones de la Fase 2 que aplicaste el 7-dic. Esas correcciones crearon 3 categorías: Tecnología, Bolsos y accesorios, y Joyería.
- **Réplica local:** la misma base con las 11 migraciones aplicadas. Ahí probé los permisos con peticiones HTTP reales (GoTrue y PostgREST), usando cuentas de prueba de admin, vendedora y anónimo.
- **Código:** servicios, componentes, rutas, AVANCE.md y la documentación de las fases 2 a 4.

## 2. Tabla `categories` (nombres reales)

| Columna | Tipo | Restricción |
| --- | --- | --- |
| id | uuid | PK, `gen_random_uuid()` |
| name | varchar(100) | NOT NULL, índice único sobre `lower(name)` |
| description | text | sin límite |
| icon | varchar(60) | texto libre (nombre de icono) |
| active | boolean | NOT NULL, por defecto true |
| created_at / updated_at | timestamptz | `updated_at` se actualiza con un trigger (Fase 2) |

- Ya están todos los atributos que pide el prompt. No hay columna de imagen, pero `icon` cumple esa función. **No hace falta crear tabla ni columnas.**
- **Relación con productos:** `products.category_id` apunta a `categories(id)` con **ON DELETE RESTRICT**. No se puede borrar una categoría que tenga productos.
- **Historial:** las ventas guardan el producto, no la categoría, así que desactivar una categoría no toca ventas ni movimientos.
- **Auditoría:** los cambios en `categories` ya quedan en `audit_logs`.

## 3. Permisos y RLS actuales

| Quién | Ve | Puede modificar |
| --- | --- | --- |
| Anónimo | Solo las activas (`categories_public_read`) | Nada. Solo tiene permiso SELECT. |
| Vendedora | Solo las activas (`categories_authenticated_read`) | Nada. `categories_admin_manage` exige `is_admin()`. |
| Admin (Daniel) | Todas | Puede crear y editar. Nadie tiene permiso DELETE, así que no se pueden borrar. |

- El rol sale de `profiles.role`, a través de `current_user_role()` e `is_admin()`. Solo cuenta si el perfil está activo.
- El frontend usa solo la clave anon; `service_role` solo aparece en `src/` dentro de un comentario que advierte no usarla.

**Comprobado en la réplica:**
- El anónimo y la vendedora reciben 3 categorías; el admin recibe 4, incluida la inactiva.
- Si la vendedora intenta crear una categoría, el sistema responde «new row violates row-level security policy».
- Si la vendedora intenta editar una, no se modifica ninguna fila.
- Si el anónimo intenta crear una, responde «permission denied».
- Si el admin intenta borrar una, responde «permission denied».

## 4. Problemas encontrados

| Id | Problema | Comprobado | Propuesta |
| --- | --- | --- | --- |
| P5-01 | La base acepta un nombre de solo espacios. Además, «Bolsos» y «Bolsos␠» cuentan como nombres distintos, porque el índice no recorta espacios. | Sí: el admin creó una categoría `"   "` (la borré después). | Una restricción CHECK: el nombre va sin espacios al inicio, al final ni dobles, y tiene de 2 a 60 caracteres. Descripción de hasta 300 caracteres. Icono en minúsculas, números y guiones. |
| P5-02 | Si una categoría se desactiva, la vendedora ve sus propios productos de esa categoría **sin nombre de categoría**: RLS le oculta la inactiva. | Sí: devuelve `categories: null`. | Política adicional de solo lectura: cada vendedora puede leer las categorías inactivas **que usan sus propios productos**. No da permisos de escritura ni muestra otras categorías. |
| P5-03 | Una vendedora puede asignar una categoría **inactiva** a su producto. | Sí: el cambio se guardó (lo revertí). | Un trigger en `products` que rechaza una categoría inactiva al crear el producto o al cambiarle la categoría. Los productos que ya la tienen no se tocan. |
| P5-04 | El menú de navegación no muestra las categorías. Solo aparecen en la portada y en los filtros. | Revisión de código | Añadir «Categorías» al menú (escritorio y celular), cargadas de la base. |
| P5-05 | No hay pantalla para administrar categorías. | Revisión de código | Nueva página `/admin/categorias`. |
| P5-06 | Los iconos se eligen con un mapa fijo en `iconoCategoria.js`. | Revisión de código | Mantener una lista de iconos disponibles para elegir en el formulario. Las categorías en sí siguen siendo 100 % de la base. |

Lo que ya cumple y no se toca:
- La portada, los filtros del catálogo y la ruta `/catalogo?categoria=<id>` ya usan las categorías activas de la base.
- Una categoría sin productos ya muestra un estado vacío.

## 5. Propuesta de implementación

### Base de datos (una migración incremental, `20261207120000_categorias_fase5.sql`)

- Corrige P5-01, P5-02 y P5-03. No borra datos, no recrea tablas y no debilita ninguna política.
- Antes de crear la restricción comprueba los nombres actuales. Tus 3 categorías la cumplen. Si alguna no la cumpliera, la migración se detiene sin cambiar nada.
- Se entrega como archivo para el SQL Editor, con pruebas que se revierten solas, igual que en la Fase 2.
- **Las categorías no se pueden eliminar, solo desactivar.** Se mantiene que nadie tenga permiso DELETE; la protección ON DELETE RESTRICT sigue ahí como respaldo.

### Decisión de comportamiento (se mantiene la actual)

- Si una categoría se desactiva, **sus productos dejan de verse en el catálogo público**, porque la vista `catalog_products` ya lo hace así.
- Los productos no se borran ni cambian de categoría, y vuelven a verse al reactivarla.
- El aviso de confirmación dirá cuántos productos quedarán ocultos.

### Interfaz

| Archivo | Cambio |
| --- | --- |
| `src/services/categoriesService.js` | `createCategory`, `updateCategory`, `setCategoryActive`, `countProductsByCategory`, y traducción de errores (duplicado, formato) a mensajes claros. |
| `src/utils/categorias.js` (nuevo) | `normalizarNombre` (recorta espacios) y `validarCategoria` (obligatorio, longitudes, duplicado). |
| `src/context/CategoriasContext.jsx` (nuevo) | Categorías activas compartidas por el menú, la portada y los filtros. Cuando Daniel guarda un cambio se recargan sin refrescar la página. |
| `src/pages/admin/CategoriesPage.jsx` (nuevo) | «Gestión de categorías»: botón Nueva categoría, buscador, filtro por estado (todas, activas o inactivas), tabla con productos por categoría, y acciones Editar y Activar/Desactivar con confirmación. |
| `src/components/categories/CategoryForm.jsx` (nuevo) | Formulario en un Modal de la Fase 4 con nombre, descripción y selector de icono, y errores debajo de cada campo. |
| `src/components/categories/CategorySelect.jsx` (nuevo) | Selector de categorías activas, listo para el formulario de productos de la Fase 6. Si el producto tiene una categoría inactiva, la muestra marcada como «(inactiva)» y no deja elegir otras inactivas. |
| `Header.jsx`, `navegacion.js`, `AppRouter.jsx`, `paths.js` | Menú «Categorías» y enlace en el panel admin; ruta protegida solo para admin. |

**Regla de duplicados:**
- Se comparan los nombres sin distinguir mayúsculas y con los espacios normalizados. Eso lo garantiza la base de datos.
- Además, el formulario avisa (sin bloquear) si un nombre solo se diferencia por las tildes, por ejemplo «Joyeria» y «Joyería».

### Pruebas (etapa 5)

**En la réplica local, con navegador y HTTP:**
- Las pruebas de Daniel, Any, Even, el cliente público y la integridad que pide el prompt.
- Que una vendedora no pueda crear, editar, desactivar ni borrar.
- Que una categoría inactiva no aparezca en público.
- Que los productos y las ventas sigan intactos al desactivar.
- Que la base rechace el borrado y una categoría inactiva en un producto nuevo.
- Regresión completa de las fases 3 y 4.

**En producción, con tus cuentas:**
- Una lista corta de pruebas.
- Ojo: una categoría de prueba no se podrá borrar después, solo desactivar. Por eso propongo probar editando y reactivando una existente, o crear «Prueba» y dejarla inactiva.

**Elegir categoría al registrar un producto** depende del formulario de productos (Fase 6). En esta fase se prueba el selector por sí solo y la protección de la base (P5-03).

## 6. Qué necesito de ti

Tu aprobación de esta propuesta. Después, cuando te lo entregue, tendrás que pegar un archivo SQL en el SQL Editor de Supabase.
