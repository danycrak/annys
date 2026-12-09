# DOCUMENTACION_UI_UX.md · Interfaz y experiencia de usuario (Fase 4)

**Fecha:** 7 de diciembre de 2026 · **Alcance aprobado:** opción A (diseño completo + módulos del panel en
**solo lectura**; los formularios de alta y edición llegan en la siguiente fase).

## 1. Identidad visual
Se mantiene la identidad aprobada en la Fase 1 (`BRAND.md`): logo original (siempre imagen, dentro de un
círculo blanco), rosa pastel `#FCC0E4` para fondos y acentos, rosa profundo `#B0306E` para la acción principal,
negro `#111111` para texto y elementos secundarios, verde `#0E7A3E` para WhatsApp. Poppins (títulos y
precios), Inter (interfaz), Great Vibes (solo la frase "Tu bazar online" de la portada).

### Tokens nuevos (`src/styles/variables.css`)
| Token | Valor | Uso |
|---|---|---|
| `--color-superficie` | `#FFFFFF` | Tarjetas, tablas y paneles |
| `--color-panel-fondo` | `#F7F4F6` | Fondo del área privada (más neutro que el público) |
| `--color-exito-suave` · `--color-aviso-suave` · `--color-error-suave` · `--color-info-suave` | `#E6F4EC` · `#FFF4DC` · `#FCE8E6` · `#E7EFFA` | Fondos de insignias y avisos |
| `--alto-control` | `44px` | Mínimo táctil de botones, campos y enlaces de menú |
| `--z-header` · `--z-barra-movil` · `--z-cajon` · `--z-modal` · `--z-toast` | 10 · 30 · 40 · 50 · 60 | Orden de capas |
| `--ancho-lateral` · `--alto-nav-movil` | `264px` · `64px` | Menú lateral y barra inferior del panel |

Ningún token existente cambió de valor.

### Jerarquía y estados
- Títulos: h1 público con `clamp()` hasta 52 px; h1 del panel 28 px; h2 22 px; cuerpo 16 px; nunca menos de 12 px.
- Cifras con `font-variant-numeric: tabular-nums` (clase `.cifra`) para alinear importes.
- Botones: normal, hover, foco (anillo rosa 3 px), pulsado, deshabilitado y **cargando** (icono girando y
  `aria-busy`). Variantes: primario, secundario, contorno, fantasma, peligro, WhatsApp; tamaños 44 px y 36 px.
- Insignias por estado: verde disponible/pagada, ámbar stock bajo/parcial, rojo agotado/por cobrar, rosa destacado.

## 2. Navegación

### Pública
| Ruta | Contenido |
|---|---|
| `/` | Encabezado con buscador, categorías dinámicas, destacados, franja "Comprar en ANNYS es fácil", recién llegados |
| `/catalogo` | Buscador, chips de categoría, filtro por vendedor, orden (novedades, precio ↑, precio ↓), "Ver más" de 24 en 24. Filtros en la URL: `?q=`, `?categoria=`, `?vendedor=`, `?orden=` |
| `/producto/:id` | Galería, migas de pan, precio, vendedor, WhatsApp, copiar enlace, descripción, relacionados |
| `/guia-de-estilo`, `/diagnostico` | Internas: siguen existiendo pero ya no están en el menú; la guía avisa que todo es de ejemplo |

Cabecera: logo, buscador (escritorio) o botones de búsqueda y menú (celular), Inicio, Catálogo e
"Ingresar"/"Mi panel". Esc cierra el menú móvil. Pie: marca, cómo comprar, enlaces y avisos legales básicos
(sin direcciones ni datos inventados).

### Privada
| Ruta | Admin (Daniel) | Vendedor (Any, Even) |
|---|---|---|
| `/admin` | Resumen general, comparación por vendedor, stock bajo, actividad, accesos, ANNYS AI (próximamente) | Acceso denegado |
| `/admin/equipo` | Equipo con rol, WhatsApp y estado | Acceso denegado |
| `/seller` | "Mi tienda": solo sus datos de tecnología | "Mi panel": avisos, indicadores, actividad, stock bajo |
| `/panel/productos` | Todos, filtro por vendedor | Los suyos |
| `/panel/inventario` | Existencias y movimientos de todos | Los suyos |
| `/panel/ventas` · `/panel/gastos` | Por mes, filtro por vendedor | Por mes, los suyos |
| `/panel/informes` | Estado de resultados, tabla por vendedor, cierres, imprimir | El suyo |
| `/perfil` | Sin cambios de lógica | Sin cambios de lógica |

Escritorio (≥ 1024 px): menú lateral fijo agrupado (Administración, Operación/Mi negocio, Cuenta) con
"Cerrar sesión" debajo. Celular y tablet: barra superior (logo y acceso al perfil) y **barra inferior** con
Inicio, Productos, Ventas, Informes y Menú (abre el cajón completo; Esc o el velo lo cierran).

El menú solo decide qué se muestra. Los permisos reales siguen en `ProtectedRoute` (rutas) y RLS (datos):
aunque un vendedor escriba `?vendedor=<otro>` en la URL, el filtro se ignora y RLS solo le entrega lo suyo.

## 3. Catálogo público y seguridad
- Solo se leen las vistas `catalog_products`, `catalog_product_images` y `public_seller_contacts`. Ninguna
  respuesta pública contiene `cost_price`, `stock` exacto ni `unit_cost` (comprobado en las pruebas).
- **Agotados e inactivos no se muestran** (`in_stock = true` en la consulta). Si alguien abre el enlace de un
  producto agotado o inactivo, ve "Este producto no está disponible" con acceso al catálogo.
- Botón de WhatsApp: abre `wa.me/<número del vendedor>` con el mensaje
  `Hola {vendedor}, me interesa "{producto}" ({precio}) que vi en ANNYS: {enlace}`. No registra ventas.
- Si el vendedor no tiene WhatsApp se muestra "Contacto por WhatsApp no disponible por ahora" (no un botón
  muerto), y el vendedor ve un aviso en su panel para agregarlo en Mi perfil.
- Portada (ajuste 7-dic): franja corta con "Tu bazar online" y buscador (solo en celular), luego Destacados, Recién llegados (12), Categorías y al final la presentación de ANNYS y "Cómo comprar".
- Sin productos publicados la portada muestra un estado vacío honesto; nunca productos de ejemplo.

## 4. Cálculos del panel (sin inventar cifras)
Todo sale de Supabase en el momento (`src/services/panelService.js`), en hora de Ecuador:
- **Ventas del mes**: suma de `sales.total` de ventas completadas (ya con descuento).
- **Costo de lo vendido**: `sale_items.quantity × unit_cost` de esas ventas.
- **Ganancia bruta** = ventas − costo · **Ganancia neta** = bruta − gastos del mes · **Margen** = bruta / ventas.
- **Por cobrar** = total − `amount_paid` de las ventas completadas.
- **Stock bajo**: productos activos con `stock ≤ minimum_stock`.
- **Valor del inventario**: `stock × cost_price` de productos activos (privado).
- **Avisos del vendedor** (no hay tabla de notificaciones): falta WhatsApp, sin productos, stock bajo, por cobrar.
- Límite conocido: Supabase entrega hasta 1000 filas por consulta. Alcanza para el volumen actual; si se
  supera, los totales pasarán a funciones SQL (fase de reportes).

## 5. Diseño adaptable
| Ancho | Comportamiento |
|---|---|
| < 640 px | Rejilla de productos en 2 columnas, chips de categoría desplazables, tablas convertidas en tarjetas (< 720 px), indicadores en 2 columnas, barra inferior en el panel |
| 640–1023 px | 3 columnas de productos; panel con barra inferior |
| ≥ 900 px | Buscador dentro de la cabecera pública; detalle de producto en 2 columnas con galería fija |
| ≥ 1024 px | 4 columnas de productos; menú lateral fijo en el panel |

Márgenes seguros (`env(safe-area-inset-bottom)`) en la barra inferior y en los avisos, para la futura app
Android con Capacitor. Nada depende del hover.

## 6. Accesibilidad
Etiquetas en todos los campos y filtros, foco visible, `role="search"` en buscadores, `aria-pressed` en chips
y miniaturas, `aria-live` en contadores y avisos, `aria-current` en migas de pan, textos alternativos, flechas
del teclado en la galería, Esc en menús y ventanas, modales con `<dialog>` (foco atrapado y devuelto),
`prefers-reduced-motion` respetado, contraste de la paleta ya verificado (≥ 4.5:1).

## 7. Decisiones
| Decisión | Motivo |
|---|---|
| Módulos del panel en solo lectura (opción A) | No modificar datos reales en pruebas visuales; formularios en la fase funcional |
| Filtros en la URL | Se pueden recargar, compartir y usar con el botón Atrás |
| Datos de un filtro viejo no se muestran mientras carga el nuevo | Evita ver cifras de otro vendedor o mes por un instante |
| Comparación por vendedor en filas separadas | Pedido explícito: no mezclar ventas, gastos ni inventarios |
| ANNYS AI como tarjeta informativa, no botón | El prompt prohíbe botones que no hacen nada |
| Sin filtro "mostrar agotados" | El prompt pide ocultarlos hasta aprobar esa función |
| `dashboardService.js` reemplazado por `panelService.js` | Un solo lugar para las lecturas del panel |
