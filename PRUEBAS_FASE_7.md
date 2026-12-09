# Pruebas · Fase 7 (catálogo público y WhatsApp)

Fecha: 8-dic-2026. Las secciones 1 a 3 se **ejecutaron de verdad** en la réplica local de tu base (migraciones hasta
la Fase 7, Supabase Auth y PostgREST reales y cuentas de prueba con los mismos roles). **No en producción.**
La sección 4 es lo que falta comprobar con tus datos y en el sitio publicado.

Datos de prueba: 12 productos (1 agotado: Mouse; 1 inactivo: Cable HDMI). Daniel y Any tienen WhatsApp; Even no
tiene (caso «sin WhatsApp»). WhatsApp se interceptó en el navegador: no se abrió ningún chat real.

## 1. Navegador y API · `e2e7.cjs`

### Resultado: 63 de 63 OK

P = cliente público, D = detalle, W = WhatsApp, S = seguridad, V = vendedora, M = celular (390 px), Z = consola.

| Prueba | Resultado |
|---|---|
| P01 Portada: «Nuestros vendedores» con los 3 que venden y sus categorías | ✅ |
| P02 Portada: recién llegados y acceso al catálogo | ✅ |
| P03 Catálogo sin sesión: 10 disponibles (sin agotado ni inactivo) | ✅ |
| P04 Tarjeta con descripción breve y disponibilidad | ✅ |
| P05 Búsqueda por descripción: «antirrobo» encuentra la mochila | ✅ |
| P06 Búsqueda por nombre: «perla» | ✅ |
| P07 Búsqueda con caracteres especiales «100%» sin error | ✅ |
| P07 Búsqueda con caracteres especiales «a,b» sin error | ✅ |
| P07 Búsqueda con caracteres especiales «x"y(z)» sin error | ✅ |
| P07 Búsqueda con caracteres especiales «*» sin error | ✅ |
| P08 Rango de precio 15–25: 4 productos | ✅ |
| P09 Precio mínimo mayor que el máximo: aviso y no filtra | ✅ |
| P10 «Incluir agotados»: 11 productos, el agotado marcado «Agotado» y botón «Preguntar» | ✅ |
| P11 Ningún inactivo, ni con agotados incluidos | ✅ |
| P12 Orden por nombre (A–Z) | ✅ |
| P13 Orden por menor precio | ✅ |
| P14 Categoría + búsqueda combinadas | ✅ |
| P15 «Limpiar filtros» vuelve a los 10 y limpia la dirección | ✅ |
| P16 Filtro por vendedor (Any: 4 productos) | ✅ |
| P17 Sin resultados: mensaje y botón para limpiar | ✅ |
| P18 Paginación disponible en la API (rango) | ✅ |
| D01 Detalle: nombre, precio, descripción completa, categoría y vendedor | ✅ |
| D02 Galería con varias fotos | ✅ |
| D03 WhatsApp al número de Any (dueña del producto) | ✅ |
| D04 Mensaje con el formato pedido | ✅ |
| D05 Metadatos del producto (título, descripción, canónico, og:image) | ✅ |
| D06 Datos estructurados schema.org Product (precio y disponible) | ✅ |
| D07 «Ver todos sus productos» lleva al catálogo de Any | ✅ |
| D08 Agotado: marcado «Agotado», sin «Disponible», botón «Preguntar por disponibilidad» | ✅ |
| D09 Agotado: mensaje pregunta si vuelve y schema.org OutOfStock | ✅ |
| D10 Producto inactivo: «no está disponible» | ✅ |
| W01 Even sin WhatsApp: aviso y ningún enlace a WhatsApp | ✅ |
| W02 Producto de Daniel: su número | ✅ |
| W03 Abrir WhatsApp no crea ninguna venta | ✅ |
| W04 Número guardado como 0990000001: el enlace usa 593990000001 | ✅ |
| W05 Número no válido: no se abre un enlace roto | ✅ |
| W06 Catálogo: cada tarjeta lleva al WhatsApp de su propio vendedor | ✅ |
| S01 Respuestas de red públicas sin costo, correo, stock exacto ni claves | ✅ |
| S02 products (costo): el público no puede consultarlo | ✅ |
| S03 profiles (correos): el público no puede consultarlo | ✅ |
| S04 product_images: el público no puede consultarlo | ✅ |
| S05 sales: el público no puede consultarlo | ✅ |
| S06 inventory_movements: el público no puede consultarlo | ✅ |
| S07 La vista del catálogo no tiene costo | ✅ |
| S08 La vista de vendedores no tiene correo | ✅ |
| S09 Vista de vendedores: solo nombre, WhatsApp y categorías de quienes venden | ✅ |
| S10 Vendedor sin productos publicados: no aparece (ni su WhatsApp) | ✅ |
| S11 Producto inactivo inaccesible también por la API | ✅ |
| S12 Fotos de un producto inactivo no se listan | ✅ |
| S13 El código publicado no contiene claves secretas (sb_secret_… ni JWT service_role) | ✅ |
| V01 Perfil: número no válido rechazado con mensaje claro | ✅ |
| V02 Perfil: muestra cómo quedará el número | ✅ |
| V03 Perfil: 0990000002 se guarda como 593990000002 | ✅ |
| V04 Sus productos publicados aparecen y usan su WhatsApp | ✅ |
| V05 Un producto que desactiva deja de aparecer | ✅ |
| M01 Celular sin desbordes: / | ✅ |
| M01 Celular sin desbordes: /catalogo | ✅ |
| M01 Celular sin desbordes: /catalogo?disponibilidad=todos&min=10&max=30 | ✅ |
| M01 Celular sin desbordes: /producto/b0000000-0000-4000-8000-000000000006 | ✅ |
| M01 Celular sin desbordes: /producto/b0000000-0000-4000-8000-000000000004 | ✅ |
| M03 Celular: filtros plegados, se abren y muestran cuántos hay activos | ✅ |
| M02 Botón de WhatsApp visible en el celular | ✅ |
| Z01 Sin errores de consola | ✅ |

## 2. Vista previa al compartir · simulación de `middleware.js`

### Resultado: 12 de 12 OK

Se ejecutó el middleware con peticiones simuladas contra la réplica (no en Vercel).

| Prueba | Resultado |
|---|---|
| M01 Robot de WhatsApp: título del producto | ✅ |
| M02 og:image con la foto principal del producto (URL absoluta) | ✅ |
| M03 og:description con precio | ✅ |
| M04 Sin duplicados de og:title | ✅ |
| M05 Sin costo ni stock en la respuesta | ✅ |
| M06 Persona (navegador): no interviene, app normal | ✅ |
| M07 Producto inactivo: no genera vista previa | ✅ |
| M08 Id inválido: no consulta nada | ✅ |
| M09 Sin variables de entorno: no interviene | ✅ |
| M10 Supabase caído: no rompe la página | ✅ |
| M11 Escapa HTML | ✅ |
| M12 Producto agotado: la vista previa dice "Agotado" | ✅ |

## 3. Regresión (réplica local)

| Conjunto | Resultado |
|---|---|
| Paquete `05_aplicar_fase7_catalogo.sql` | ✅ 4 de 4 comprobaciones `ok = true` |
| Fase 6 · SQL / navegador | ✅ 52 de 52 / ✅ 72 de 72 |
| Fase 5 · SQL / navegador | ✅ 40 de 40 / ✅ 48 de 48 |
| Fase 4 · navegador | ✅ 72 de 72 |
| Fase 3 · navegador | ✅ 42 de 42 (en la primera pasada falló una vez la 2c por tiempo de carga; repetida, pasó) |
| `npm run lint` / `npm run build` | ✅ sin avisos / ✅ |

Algunas pruebas de fases anteriores se **actualizaron** porque el comportamiento cambió a propósito con esta fase:
- Un agotado ahora se ve marcado «Agotado».
- El aviso «sin WhatsApp» cambió de texto.
- El botón «Limpiar filtros» reemplaza a «Ver todos los productos».
- La portada tiene la sección «Nuestros vendedores».
- El mensaje de error del WhatsApp en el perfil cambió.

## 4. Pendiente con tus datos reales y el sitio publicado

1. [ ] SQL Editor: ejecutar `supabase/auditoria/05_aplicar_fase7_catalogo.sql` → 4 filas con `ok = true`.
2. [ ] SQL Editor: correr la consulta comentada al final de ese archivo y confirmar `formato_ecuador_ok = true` para Daniel, Any y Even. Si alguno sale `false`, que guarde de nuevo su número en «Mi perfil».
3. [ ] En un celular, sin iniciar sesión: buscar, filtrar por precio y categoría, abrir un producto y tocar WhatsApp en un producto de **cada** vendedor. Comprobar que abre el chat correcto con el mensaje.
4. [ ] Confirmar que, tras esas consultas, no aparece ninguna venta nueva en el panel.
5. [ ] Si un vendedor no tiene WhatsApp, su producto muestra «Este vendedor aún no tiene WhatsApp registrado».
6. [ ] En Vercel: definir `VITE_SUPABASE_URL` y `VITE_SUPABASE_ANON_KEY`, publicar, pegar el enlace de un producto en WhatsApp y ver la vista previa con su foto.
7. [ ] En el navegador (F12 → Red), revisar que ninguna respuesta pública contenga `cost_price`, `email` ni `stock`.
