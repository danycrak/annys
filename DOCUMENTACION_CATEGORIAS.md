# Documentación · Categorías dinámicas (Fase 5)

## 1. Qué hace

Daniel (admin) administra las categorías desde el panel. Cualquier categoría activa aparece sola en:
- el menú «Categorías» de la tienda;
- la portada;
- los filtros del catálogo;
- el selector de categoría de los productos.

No hay ninguna categoría escrita en el código.

## 2. Datos (tabla real `categories`)

| Columna | Uso | Regla (en la base y en el formulario) |
|---|---|---|
| `id` | Identificador (uuid) | Lo genera la base; es lo que guarda `products.category_id` |
| `name` | Nombre visible | Obligatorio, de 2 a 60 caracteres, sin espacios al inicio, al final ni dobles. Único sin distinguir mayúsculas (índice `lower(name)`) |
| `description` | Texto en el catálogo | Opcional, hasta 300 caracteres |
| `icon` | Dibujo de la categoría | Opcional; minúsculas, números y guiones (p. ej. `shopping-bag`) |
| `active` | Publicada o no | Por defecto `true`. Desactivar = ocultar, nunca borrar |
| `created_at` / `updated_at` | Fechas | `updated_at` la actualiza un trigger |

No se añadieron columnas: la tabla ya tenía todo lo necesario. No hay imagen; el icono cumple esa función.

**Regla de duplicados:**
- La base no deja guardar dos nombres iguales aunque cambien las mayúsculas o los espacios.
- El formulario también **avisa** (sin bloquear) si el nombre solo se diferencia por las tildes, por ejemplo «Joyeria» y «Joyería». Hay que pulsar «Sí, guardar igualmente» para confirmar.

## 3. Permisos

| Acción | Admin | Vendedora | Público |
|---|---|---|---|
| Ver categorías activas | ✅ | ✅ | ✅ |
| Ver categorías inactivas | ✅ todas | Solo las que usan sus productos (P5-02) | ❌ |
| Crear, editar, activar, desactivar | ✅ | ❌ (RLS) | ❌ (sin permiso) |
| Borrar | ❌ nadie (sin permiso DELETE; además ON DELETE RESTRICT) | ❌ | ❌ |
| Asignar una categoría inactiva a un producto | ❌ (trigger P5-03) | ❌ | — |

Lo que hace cumplir los permisos:
- La interfaz solo oculta opciones; los permisos reales están en **RLS** y en la base.
- La ruta `/admin/categorias` está además protegida por rol (`ProtectedRoute roles={['admin']}`).
- El frontend usa solo la clave anon.

## 4. Qué pasa al desactivar una categoría

- **Los productos:**
  - no se borran ni cambian de categoría;
  - dejan de verse en el catálogo público mientras la categoría esté inactiva (vista `catalog_products`);
  - se siguen viendo en el panel con «(inactiva)».
- **Las ventas, los movimientos de inventario y los cierres** no cambian, porque guardan el producto, no la categoría.
- **Productos nuevos:** no pueden usarla.
- **Productos que ya la tienen:** pueden seguir editándose sin perderla, o pasar a una categoría activa.
- **Reactivarla** devuelve todo a la tienda.

## 5. Archivos

| Archivo | Qué es |
|---|---|
| `supabase/migrations/20261207120000_categorias_fase5.sql` | Migración P5-01 a P5-03 (incremental, idempotente) |
| `supabase/auditoria/03_aplicar_fase5_categorias.sql` | La misma migración, lista para el SQL Editor, con comprobación final |
| `supabase/tests/02_pruebas_fase5.sql` | 40 pruebas de permisos e integridad que se revierten solas |
| `src/services/categoriesService.js` | `listCategories`, `listActiveCategories`, `listCategoriesAdmin` (con nº de productos), `createCategory`, `updateCategory`, `setCategoryActive`, `mensajeErrorCategoria` |
| `src/utils/categorias.js` | `normalizarNombre`, `validarCategoria`, `LIMITES_CATEGORIA` |
| `src/context/CategoriasContext.jsx` + `src/hooks/useCategorias.js` | Categorías activas compartidas y `recargar()` |
| `src/pages/admin/CategoriesPage.jsx` | «Gestión de categorías» (`/admin/categorias`) |
| `src/components/categories/CategoryForm.jsx` | Formulario crear/editar en un Modal, con selector de icono |
| `src/components/categories/CategorySelect.jsx` | Selector para el formulario de productos (Fase 6) |
| `src/components/layout/MenuCategorias.jsx` | Menú «Categorías» de la cabecera |
| `src/components/catalog/iconoCategoria.js` | Lista de 24 iconos elegibles e `iconoCategoria(c)` |

## 6. Rutas

| Ruta | Quién | Qué |
|---|---|---|
| `/admin/categorias?q=&estado=activas\|inactivas` | Admin | Gestión de categorías |
| `/catalogo?categoria=<id>` | Todos | Productos de una categoría activa; si está inactiva o no existe: «Categoría no disponible» |

## 7. Cómo usar `CategorySelect` en la Fase 6

```jsx
<CategorySelect
  valor={form.categoryId}
  onCambiar={(id) => setForm((f) => ({ ...f, categoryId: id }))}
  categoriaActual={producto?.categoria} // { id, name } guardada, aunque esté inactiva
  error={errores.categoryId}
/>
```

Si la base rechaza una categoría inactiva, devuelve el código `23514` con el mensaje «La categoría elegida está inactiva o no existe.».

## 8. Decisiones técnicas

- **Sin borrado físico.** Se mantiene que nadie tenga permiso DELETE. Así ninguna categoría con historial se puede perder por error.
- **Productos ocultos con su categoría inactiva.** Es el comportamiento que ya tenía la vista pública, y se avisa en la confirmación.
- **Sin tiempo real.** Los cambios del admin se reflejan al instante en su propio navegador. Los demás visitantes los ven al abrir o recargar la tienda.
