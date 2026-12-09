# PRUEBAS_FASE_4.md · Pruebas de la interfaz (Fase 4)

## 1. Réplica local (7-dic-2026)
Entorno: Postgres de Supabase 17.6 con las 11 migraciones del proyecto, Supabase Auth (GoTrue 2.186),
PostgREST 13 y el navegador Chrome automatizado. **Datos de prueba inventados** (12 productos, 6 ventas,
3 gastos, 4 usuarios ficticios `@annys.test`); tus datos reales no se tocaron.

Escenario de prueba: 1 producto agotado, 1 inactivo, 1 sin fotos, 4 con stock bajo, una vendedora sin
WhatsApp, una venta devuelta, una venta de noviembre y una categoría inactiva.

### Resultado: 72 de 72 pruebas nuevas OK, sin errores en la consola
| Código | Prueba | Resultado |
|---|---|---|
| P01 | Portada: categorías desde Supabase (3 activas, sin la inactiva) | ✅ |
| P02 | Portada sin el texto antiguo "Fase 1" | ✅ |
| P03 | Portada: sección Destacados con 3 productos | ✅ |
| P03b | Portada: productos primero, categorías después y texto al final (cambio pedido el 7-dic) | ✅ |
| P03c | Portada en escritorio: sin buscador duplicado (usa el de la cabecera) | ✅ |
| P03d | Portada en celular: buscador visible y un producto ya en la primera pantalla | ✅ |
| P04 | Menú público sin "Guía de estilo" | ✅ |
| P05 | Buscar desde la portada lleva al catálogo filtrado | ✅ |
| P06 | Catálogo: 10 disponibles (sin agotado ni inactivo) | ✅ |
| P07 | Contador "10 productos" | ✅ |
| P08 | Filtro por categoría Joyería: 3 | ✅ |
| P09 | Orden por precio ascendente | ✅ |
| P10 | Filtros conservados en la URL al recargar | ✅ |
| P11 | Búsqueda sin resultados: estado vacío con acción | ✅ |
| P12 | Detalle: WhatsApp al número del vendedor | ✅ |
| P13 | Mensaje con nombre, precio y enlace del producto | ✅ |
| P14 | Galería con 3 miniaturas | ✅ |
| P15 | Galería cambia la foto | ✅ |
| P16 | Copiar enlace muestra aviso (toast) | ✅ |
| P17 | Vendedor sin WhatsApp: aviso en lugar de botón muerto | ✅ |
| P18 | Producto agotado no se muestra al público | ✅ |
| P19 | Producto inactivo no se muestra al público | ✅ |
| P20 | Id inválido: mensaje claro | ✅ |
| P21 | Página 404 con acciones | ✅ |
| P22 | Ninguna respuesta pública contiene costos ni stock exacto | ✅ |
| P23 | Error de red: estado de error con Reintentar | ✅ |
| P24 | Reintentar recupera el catálogo | ✅ |
| P25 | Filtro por vendedor en el catálogo (Any: 4) | ✅ |
| M01 | Sin desbordamiento horizontal a 360 px: / | ✅ |
| M01 | Sin desbordamiento horizontal a 360 px: /catalogo | ✅ |
| M01 | Sin desbordamiento horizontal a 360 px: /producto/b0000000-0000-4000-8000-000000000006 | ✅ |
| M02 | Catálogo en celular: 2 columnas | ✅ |
| M03 | Buscador móvil desplegable | ✅ |
| M04 | Menú móvil abre con Catálogo e Ingresar | ✅ |
| M05 | Esc cierra el menú móvil | ✅ |
| M06 | Botón de WhatsApp en tarjeta ≥ 36 px | ✅ |
| A01 | Admin: ventas del mes reales ($115,79) | ✅ |
| A02 | Admin: ganancia neta ($32,79) | ✅ |
| A03 | Comparación: una fila por vendedor activo (3) | ✅ |
| A04 | Stock bajo lista 4 productos | ✅ |
| A05 | Menú admin incluye Equipo y Panel administrativo | ✅ |
| A06 | Productos: admin ve los 12 (incluye inactivo y agotado) | ✅ |
| A07 | Filtro por vendedor (Any: 4) | ✅ |
| A08 | Filtro stock bajo (4) | ✅ |
| A11 | Mes actual: botón "Mes siguiente" deshabilitado | ✅ |
| A09 | Ventas de diciembre: 5 (incluye devuelta) | ✅ |
| A10 | Mes anterior: noviembre con 1 venta | ✅ |
| A12 | Filtro por pago pendiente (1) | ✅ |
| A13 | Gastos de diciembre (2) | ✅ |
| A14 | Informe: estado de resultados y tabla por vendedor | ✅ |
| A15 | Inventario: movimientos visibles | ✅ |
| A16 | Equipo: 4 personas y aviso "Sin WhatsApp" (Even e inactiva) | ✅ |
| A17 | "Mi tienda" de Daniel solo con sus ventas ($61,80) | ✅ |
| A18 | Cerrar sesión: vuelve a /login con aviso | ✅ |
| S01 | Vendedora llega a /seller | ✅ |
| S02 | Aviso: falta WhatsApp con enlace a Mi perfil | ✅ |
| S03 | Menú de vendedora sin opciones de admin | ✅ |
| S04 | Solo sus 3 productos | ✅ |
| S05 | Sin filtro de vendedor | ✅ |
| S06 | Parámetro ?vendedor= de otro vendedor se ignora (sigue viendo 3 suyos) | ✅ |
| S07 | Gastos vacíos: estado vacío claro | ✅ |
| S08 | /admin: acceso denegado | ✅ |
| S09 | /admin/equipo: acceso denegado | ✅ |
| MP1 | Barra inferior visible en celular | ✅ |
| MP2 | Sin desbordamiento a 390 px: /seller | ✅ |
| MP2 | Sin desbordamiento a 390 px: /panel/productos | ✅ |
| MP2 | Sin desbordamiento a 390 px: /panel/ventas | ✅ |
| MP2 | Sin desbordamiento a 390 px: /panel/informes | ✅ |
| MP3 | Barra inferior navega a Ventas | ✅ |
| MP4 | Botón Menú abre el cajón con Cerrar sesión visible | ✅ |
| MP5 | Esc cierra el cajón | ✅ |
| MP6 | Tabla en celular como tarjetas | ✅ |

Códigos: P = catálogo público (escritorio), M = público en celular (360 px), A = Daniel (admin),
S = Even (vendedora), MP = panel en celular (390 px).

### Regresión de la Fase 3: 42 de 42 OK
Se volvió a correr la batería de la Fase 3 (inicio de sesión, rutas protegidas, recuperación de contraseña,
perfil, cuenta inactiva, intento de escalar privilegios). Solo se ajustó el guion a la nueva interfaz (el
equipo ahora está en `/admin/equipo` y el menú móvil se abre desde la barra inferior).

### Otras comprobaciones
| Comprobación | Resultado |
|---|---|
| `npm run lint` (oxlint) | ✅ 0 advertencias |
| `npm run build` | ✅ sin advertencias |
| Capturas revisadas a 1280 px y 390 px (portada, catálogo, detalle, 8 vistas del admin, 3 de vendedora) | ✅ |

## 2. Con tus cuentas reales (solo mirar, sin modificar datos)
Ejecuta `npm run dev` y usa una ventana de incógnito por cuenta.

| # | Pasos | Resultado esperado | ✔ |
|---|---|---|---|
| 1 | Abre `http://localhost:5173/` sin iniciar sesión | Portada con tus categorías reales; si no hay productos publicados, el mensaje "Pronto verás aquí nuestros productos" | ☐ |
| 2 | Entra a **Catálogo**, prueba buscar, filtrar por categoría y ordenar por precio | Solo productos disponibles; los filtros cambian la lista | ☐ |
| 3 | Abre un producto y pulsa **Consultar por WhatsApp** | Abre WhatsApp con el número del vendedor y el nombre del producto (no hace falta enviar el mensaje) | ☐ |
| 4 | Entra como Daniel | Panel administrativo con cifras reales del mes y una fila por vendedor | ☐ |
| 5 | Como Daniel, recorre Productos, Inventario, Ventas, Gastos, Informes y Equipo | Cada página carga o muestra un mensaje de "sin registros" claro | ☐ |
| 6 | Entra como Any o Even | "Mi panel" solo con sus datos; sin opciones de Equipo ni Panel administrativo | ☐ |
| 7 | En el celular (o con la ventana estrecha) recorre el panel | Barra inferior con Inicio, Productos, Ventas, Informes y Menú; "Cerrar sesión" dentro de Menú | ☐ |

Si algo no se ve bien, envíame una captura con la dirección de la página.
