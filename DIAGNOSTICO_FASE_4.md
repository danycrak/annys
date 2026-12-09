# DIAGNÓSTICO_FASE_4.md · Interfaz y experiencia de usuario (UI/UX)

**Fecha:** 7 de diciembre de 2026
**Etapas cubiertas:** 1 (diagnóstico) y 2 (propuesta visual).
**Etapa 3:** espera tu aprobación. No se ha modificado ningún archivo de código.

---

## ETAPA 1 · Diagnóstico

### 1.1 Qué se revisó
- Estructura de `src/` (73 archivos), `package.json`, rutas, estilos, componentes y servicios.
- AuthContext, ProtectedRoute y PanelLayout (Fase 3).
- Esquema real de la base (migración línea base + vistas `catalog_*` de la Fase 2).
- `AVANCE.md`, `BRAND.md`, `ARQUITECTURA.md`, `REQUERIMIENTOS.md`.

### 1.2 Dependencias instaladas
React 19.3, React Router 7.18, Vite 8.4, supabase-js 2.120, lucide-react 1.88, fuentes Poppins, Inter
y Great Vibes (@fontsource), oxlint. **No hace falta instalar nada nuevo** para esta fase.

### 1.3 Lo que ya funciona y se reutiliza
| Pieza | Estado | Se reutiliza |
|---|---|---|
| Tokens de diseño `src/styles/variables.css` (colores medidos del logo, tipografías, espacios, radios, sombras) | ✅ Bien definidos, contraste comprobado en `BRAND.md` | Sí, como base del sistema visual |
| `Button` (primario, secundario, contorno, WhatsApp; 44 px táctil) | ✅ | Sí, se amplía (tamaños, cargando, solo icono) |
| `FormField` (etiqueta, ayuda, error; 44 px) | ✅ | Sí |
| `Logo` (siempre la imagen original) | ✅ | Sí |
| `Header` / `Footer` públicos, `PublicLayout` | ✅ básicos | Se rediseñan sin perder lo actual |
| AuthContext, `useAuth`, `ProtectedRoute`, pantallas de acceso | ✅ probados en Fase 3 | Sin cambios de lógica |
| `PanelLayout` (menú lateral, cajón en móvil, cerrar sesión) | ✅ | Se amplía con más secciones |
| Servicios `catalogService`, `categoriesService`, `dashboardService`, `profileService` | ✅ | Sí; se añaden funciones de lectura |
| `crearEnlaceWhatsApp`, `formatearPrecio` | ✅ | Sí |
| `getProductImageUrl` (bucket público `product-images`) | ✅ | Sí |

### 1.4 Problemas y correcciones detectadas
| # | Problema | Dónde | Propuesta |
|---|---|---|---|
| D4-01 | La portada todavía dice "Fase 1: base del proyecto lista" y muestra 3 categorías **fijas** de un archivo de configuración | `HomePage.jsx`, `config/catalog.js` | Portada nueva con categorías leídas de Supabase |
| D4-02 | `ProductCard` usa la forma antigua del producto (`precio`, `stock` exacto, `vendedor.nombre`); la vista real da `sale_price`, `in_stock`, `seller_name`, `seller_whatsapp`, `primary_image_path` | `ProductCard.jsx` | Adaptarla a la vista `catalog_products` |
| D4-03 | La vista `catalog_products` incluye productos **agotados** (`in_stock = false`). El prompt pide no mostrarlos | `catalogService.js` | Filtrar `in_stock = true` en la consulta (sin tocar la base) |
| D4-04 | Si un vendedor no tiene WhatsApp, el botón quedaría sin destino | `ProductCard` | Mostrar "Contacto no disponible" en vez de un botón muerto |
| D4-05 | El menú público enlaza a "Guía de estilo", que muestra productos **de ejemplo** que pueden confundirse con reales | `Header.jsx`, `StyleGuidePage.jsx` | Quitarla del menú público; la ruta sigue existiendo con un aviso "ejemplo" |
| D4-06 | `config/catalog.js` define el rol vendedor como `'vendedor'`, pero en la base es `'seller'` (no se usa hoy, pero confunde) | `config/catalog.js` | Corregir o eliminar la constante |
| D4-07 | Los paneles muestran los módulos como tarjetas grises "próxima fase", sin navegación | `AdminDashboard`, `SellerDashboard` | Páginas reales por módulo (ver 2.4) |
| D4-08 | No existen: catálogo, detalle de producto, búsqueda, filtros, componentes de estado (vacío, error, carga), Modal, ConfirmDialog, Toast, DataTable | — | Crearlos (ver 2.5) |
| D4-09 | `AVANCE.md` tiene la tabla "Estado general" desactualizada (Fase 2 y 3) | `AVANCE.md` | Actualizar en la Etapa 6 |
| D4-10 | Las tablas del panel (Equipo) no se adaptan a móvil | `Dashboard.css` | `DataTable` que en móvil se vuelve lista de tarjetas |

### 1.5 Datos reales disponibles (sin cambiar la base ni RLS)
| Necesidad del prompt | Fuente | Nota |
|---|---|---|
| Catálogo, filtros, detalle | Vistas `catalog_products`, `catalog_product_images` | Públicas, sin costos ni stock exacto |
| Categorías dinámicas | Tabla `categories` (solo activas para el público) | No hay `slug`: la URL usará el id |
| Ventas, por cobrar, gastos del mes | `sales`, `expenses` | Ya se usa en Fase 3 |
| **Ganancias** | `sale_items` (`line_total` − `quantity × unit_cost`) | Solo admin y el propio vendedor por RLS; nunca en público |
| **Stock bajo** | `products.stock <= products.minimum_stock` | Se calcula en el navegador con los productos que RLS permite ver |
| **Actividad reciente** | Últimas `sales` e `inventory_movements` | Daniel ve todo; cada vendedor lo suyo |
| Comparación entre vendedores | Las mismas consultas agrupadas por `seller_id` | Solo en el panel de Daniel |
| ANNYS AI | Tabla `ai_insights` existe, sin uso todavía | Tarjeta "Disponible en una fase posterior", sin botón |
| Notificaciones del vendedor | **No existe tabla de notificaciones** | Propuesta: avisos calculados (stock bajo, ventas por cobrar). Sin tabla nueva |

### 1.6 Límite importante: qué es "diseño" y qué es "funcionalidad"
El prompt pide que el vendedor encuentre productos, inventario, ventas, gastos e informes. Hoy **no existen
formularios** para crear o editar productos, subir fotos, registrar ventas ni gastos (las RPC de la base sí
existen). Construirlos es trabajo de una fase funcional, no solo visual. Ver la decisión al final.

---

## ETAPA 2 · Propuesta visual

### 2.1 Identidad (se respeta la aprobada en la Fase 1)
- **Logo original** (JPEG), siempre como imagen; en fondos de color va dentro de un círculo blanco.
- **Paleta actual** sin cambios de marca: rosa pastel `#FCC0E4` (fondos y acentos, nunca texto),
  rosa profundo `#B0306E` (acción principal), negro `#111111` (texto, secundario), WhatsApp `#0E7A3E`.
- **Tokens nuevos propuestos** (se añaden a `variables.css`, no se cambia ninguno existente):

| Token | Valor | Uso |
|---|---|---|
| `--color-superficie` | `#FFFFFF` | Tarjetas y paneles |
| `--color-panel-fondo` | `#F7F4F6` | Fondo del área privada (más neutro que el público) |
| `--color-exito-suave` / `--color-aviso-suave` / `--color-error-suave` / `--color-info-suave` | `#E6F4EC` / `#FFF4DC` / `#FCE8E6` / `#E7EFFA` | Fondos de insignias y avisos |
| `--alto-control` | `44px` | Mínimo táctil para botones, campos, enlaces de menú |
| `--z-header`, `--z-cajon`, `--z-modal`, `--z-toast` | 10 / 40 / 50 / 60 | Capas ordenadas |
| `--ancho-lateral` | `264px` | Menú lateral del panel |

- **Tipografía:** Poppins para títulos (600), Inter para interfaz y números (cifras tabulares en tablas e
  indicadores). Great Vibes solo en una frase corta de la portada.
- **Jerarquía:** h1 `--texto-3xl` (público) / `--texto-2xl` (panel); h2 `--texto-xl`; cuerpo 16 px;
  metadatos 14 px. Nunca texto de menos de 12 px.
- **Bordes y sombras:** tarjetas `--radio-lg` y `--sombra-sm` (hover `--sombra-md`); botones `--radio-pill`;
  campos `--radio-md`.
- **Estados de botón:** normal, hover (más oscuro), foco visible (anillo rosa de 3 px), pulsado,
  deshabilitado (opacidad + cursor), cargando (spinner + texto "Guardando…").
- **Iconos:** Lucide, 18–20 px en interfaz, 24 px en navegación móvil, siempre con texto o `aria-label`.

### 2.2 Navegación y rutas
**Públicas** (sin sesión):

| Ruta | Página |
|---|---|
| `/` | Inicio: encabezado con buscador, categorías, destacados, recientes, franja "Cómo comprar" (consulta por WhatsApp), pie de página |
| `/catalogo` | Catálogo con buscador, filtros y orden. Filtros en la URL: `?q=`, `?categoria=`, `?orden=` (se pueden compartir) |
| `/producto/:id` | Detalle: galería, nombre, descripción, precio, disponibilidad, vendedor y botón de WhatsApp |
| `/login` y demás de la Fase 3 | Sin cambios de lógica, ajuste visual |

**Privadas** (menú según rol; la seguridad sigue en RLS):

| Ruta | Daniel (admin) | Any / Even (vendedor) |
|---|---|---|
| `/admin` | Resumen general + comparación por vendedor | — (Acceso denegado) |
| `/seller` | "Mi tienda" (sus ventas de tecnología) | Mi resumen |
| `/panel/productos` | Todos, con filtro por vendedor | Los suyos |
| `/panel/inventario` | Stock y movimientos de todos | Los suyos |
| `/panel/ventas` | Todas, con filtro por vendedor | Las suyas |
| `/panel/gastos` | Todos, con filtro por vendedor | Los suyos |
| `/panel/informes` | Resumen mensual por vendedor | El suyo |
| `/admin/equipo` | Vendedores y su estado | — |
| `/perfil` | Sin cambios de lógica | Sin cambios de lógica |

**Móvil:** en el panel, barra inferior fija con 4 accesos (Inicio, Productos, Ventas, Más) + botón de menú
completo. En lo público, cabecera compacta con buscador desplegable y menú de cajón.

### 2.3 Catálogo público
- **ProductCard:** foto 1:1 (o recuadro rosa suave con icono si no hay foto), insignia de categoría,
  nombre (2 líneas máx.), precio grande, "Disponible", vendedor y botón **Consultar por WhatsApp**.
- **Mensaje de WhatsApp:** `Hola {vendedor}, me interesa "{producto}" ({precio}) que vi en ANNYS: {enlace al producto}`.
  Abre el número del vendedor del producto. No registra venta.
- **Rejilla:** 2 columnas en celular, 3 en tablet, 4 en escritorio.
- **Filtros:** categorías como chips desplazables en móvil y lista lateral en escritorio; orden
  (Novedades, Precio menor, Precio mayor); disponibilidad: solo se muestran disponibles (agotados ocultos,
  según el prompt).
- **Seguridad:** solo se leen las vistas públicas; nunca `cost_price`, gastos, ventas ni el stock exacto.
- **Sin datos todavía:** si no hay productos publicados, la portada muestra un estado vacío honesto
  ("Pronto verás aquí los productos") y **no** productos de ejemplo.

### 2.4 Paneles
**Daniel:**
- Indicadores del mes (datos reales): ventas, ingresos, por cobrar, gastos, **ganancia bruta** (ventas −
  costo de lo vendido) y **ganancia neta** (bruta − gastos), productos activos, unidades en stock.
- **Comparación por vendedor:** tabla Daniel / Any / Even con las mismas columnas, una fila por vendedor
  (nunca mezcla sus cifras).
- Productos con stock bajo (los 5 primeros + "Ver todos").
- Actividad reciente: últimas ventas y movimientos de inventario.
- Accesos a informes y tarjeta "ANNYS AI · disponible en una fase posterior" (no es botón).

**Any y Even:** sus indicadores del mes, avisos (stock bajo, ventas por cobrar), sus últimas ventas y
accesos rápidos. Ninguna opción administrativa.

Cuando un valor es cero o no hay registros se muestra el estado vacío correspondiente, nunca cifras
inventadas.

### 2.5 Componentes reutilizables
Ubicación: `src/components/ui/` (genéricos), `src/components/catalog/` (públicos),
`src/components/panel/` (privados). Un archivo CSS por componente, usando solo tokens.

| Grupo | Componentes |
|---|---|
| Ya existen (se amplían) | Button, FormField, Logo, Header, Footer |
| UI genéricos nuevos | Modal, ConfirmDialog, Toast (+ `useToast`), EmptyState, LoadingState (esqueletos), ErrorState (con "Reintentar"), Badge, SearchBar, Select |
| Catálogo | ProductCard (adaptada), ProductGrid, CategoryCard, FilterBar, ProductGallery, WhatsAppButton |
| Panel | Sidebar (sale de PanelLayout), MobileNavbar, StatCard, DataTable (tabla en escritorio, tarjetas en móvil), PageHeader |

### 2.6 Accesibilidad y experiencia
Etiquetas en todos los campos, foco visible, navegación con teclado (Esc cierra modales y cajones, el foco
vuelve al botón que los abrió), `aria-live` para avisos, contraste ≥ 4.5:1 (ya verificado en la paleta),
textos alternativos en fotos, tamaños táctiles de 44 px. Confirmación antes de acciones importantes
(cerrar sesión desde el móvil, y las que lleguen en fases siguientes).

### 2.7 Compatibilidad con Capacitor (Android)
Solo rutas del cliente, sin dependencias del servidor; márgenes seguros (`env(safe-area-inset-*)`) en la
barra inferior; nada depende del hover.

### 2.8 Cómo se probará (Etapa 5)
Réplica local (Postgres + Auth + API en contenedores, cuentas y productos **de prueba**, nunca tus datos):
navegación, roles, responsive en 360 / 768 / 1280 px, estados vacío, carga y error, y que el público nunca
reciba costos. `npm run lint` y `npm run build` sin advertencias. Luego te dejo una lista corta para
probar con tus cuentas reales, sin modificar datos reales.

---

## Decisión pendiente (Etapa 3)
**¿Hasta dónde llegan los módulos del panel en esta fase?**
- **A (recomendada):** páginas reales de Productos, Inventario, Ventas, Gastos e Informes con **datos de
  solo lectura** (listas, filtros, estados vacíos). Los formularios para crear y editar (productos con
  fotos, registrar venta, gasto, ajuste de inventario) quedan para la siguiente fase funcional.
  Motivo: el prompt pide no modificar datos reales en las pruebas visuales y no duplicar lógica de negocio.
- **B:** además, incluir ya los formularios de alta y edición en esta fase (más trabajo, y mezcla diseño
  con funcionalidad).
