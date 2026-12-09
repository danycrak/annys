# Diagnóstico · Fase 7 (catálogo público, detalle y WhatsApp)

Fecha: 8-dic-2026. **Etapa 1 y 2: solo inspección y propuesta. No se modificó código, base de datos, Storage ni políticas.**
Revisado sobre el código actual de tu carpeta, las migraciones de las Fases 2 a 6 (las mismas que aplicaste en
producción) y una réplica local de la base. Las consultas hechas como usuario anónimo se ejecutaron de verdad en
la réplica; en producción deben repetirse con las pruebas de la Fase 7.

## 1. Lo que ya existe (no se reconstruye)

La Fase 4 dejó una vitrina funcional. Se completa, no se rehace.

| Pieza | Estado actual |
|---|---|
| Rutas públicas | `/` (portada), `/catalogo`, `/producto/:id`, sin iniciar sesión |
| Portada | Logo, cabecera, menú «Categorías», buscador, sección «Comprar en ANNYS es fácil», Destacados (solo si hay), Recientes (12), Categorías, pie de página |
| Catálogo | Búsqueda por **nombre**, categorías dinámicas (chips), vendedor, orden (novedades y precio), 24 por página con «Ver más productos», conteo de resultados |
| Tarjeta (`catalog/ProductCard`) | Foto principal, nombre, categoría, precio, botón «Consultar» por WhatsApp |
| Detalle | Galería, nombre, descripción, categoría, precio, vendedor, botón de WhatsApp, relacionados de la misma categoría, título de pestaña por producto |
| WhatsApp | `wa.me/<número del vendedor>` con mensaje prellenado; si el vendedor no tiene número muestra «Contacto por WhatsApp no disponible por ahora». Abrir WhatsApp **no** registra ventas |
| Datos | Solo vistas `catalog_products`, `catalog_product_images`, `public_seller_contacts` y `categories` (activas) |

## 2. Seguridad pública (verificado en la réplica como usuario anónimo)

| Comprobación | Resultado |
|---|---|
| `profiles` (correos, teléfonos) | ❌ Bloqueado: «permission denied» |
| `products` (costo, stock exacto) | ❌ Bloqueado (Fase 6, P6-01) |
| `product_images`, `sales`, `expenses`, `inventory_movements` | ❌ Bloqueado |
| `catalog_products?select=cost_price` | La columna no existe en la vista |
| `public_seller_contacts?select=email` | La columna no existe en la vista |
| Productos inactivos, de vendedores inactivos o de categorías inactivas | No aparecen (filtro dentro de la vista) |
| Clave del frontend | Tu `.env.local` usa la clave **publishable** (pública). No hay `service_role` ni claves secretas en el código |

**Cómo funcionan las vistas (revisado como pediste, sin dar por hecho que son seguras):**
- Las tres vistas pertenecen a `postgres` y se ejecutan con sus permisos (no con los del visitante). Por eso
  **saltan RLS a propósito**: la protección está en la propia vista, que solo devuelve columnas públicas y solo filas
  publicadas. Tienen `security_barrier`, lo que evita que un filtro malicioso «espíe» filas ocultas.
- `anon` y `authenticated` solo tienen SELECT sobre ellas (ni insertar ni modificar).
- Supabase marca este tipo de vista con un aviso («security definer view»). Es esperado y está documentado desde la Fase 2.

**Qué expone cada vista al público:**
- `catalog_products`: nombre, descripción, precio, destacado, `in_stock` (sí/no, nunca la cantidad), categoría,
  `seller_id`, nombre y WhatsApp del vendedor, ruta de la foto principal y fechas.
- `public_seller_contacts`: `id`, nombre y WhatsApp de **todos** los vendedores activos (incluido Daniel), tengan o
  no productos publicados. La usa el filtro «Vendedor».

**Lo que no se toca:**
- Quedan dos políticas antiguas para anónimos en `products` y `product_images`. Hoy no tienen efecto, porque desde
  la Fase 6 el público no tiene permiso sobre esas tablas. Se dejan como están: quitarlas es un cambio de RLS que
  no aporta seguridad.

## 3. Hallazgos

| Id | Hallazgo | Impacto |
|---|---|---|
| D7-01 | **Formato del WhatsApp no garantizado.** La base solo exige de 8 a 15 dígitos. Un número guardado como `0991234567` pasa la validación, pero `wa.me/0991234567` **no funciona** (WhatsApp necesita `593991234567`) | El cliente abre un chat roto |
| D7-02 | El mensaje automático es de una línea («Hola Any, me interesa…») y no sigue el formato pedido (Producto / Precio / Enlace / pregunta) | Menor |
| D7-03 | La búsqueda solo mira el **nombre**, no la descripción | El cliente no encuentra «perla» si solo está en la descripción |
| D7-04 | Faltan filtros de **precio** (mínimo y máximo) y **disponibilidad**, el orden por **nombre** y el botón **«Limpiar filtros»** | Requisito del prompt |
| D7-05 | La tarjeta no muestra la **descripción breve** ni la **disponibilidad** | Requisito del prompt |
| D7-06 | Agotados: hoy **nunca** se muestran (regla de la Fase 4) y su enlace dice «no disponible». El prompt pide un filtro de disponibilidad | **Decisión tuya** (ver punto 5) |
| D7-07 | El filtro «Vendedor» lista vendedores sin productos publicados y la vista entrega su WhatsApp | Se muestra un vendedor con 0 productos. Además, el WhatsApp de quien no vende queda visible |
| D7-08 | **SEO y Open Graph.** La app es React + Vite (se arma en el navegador). Solo cambian el título de la pestaña; la descripción no. WhatsApp y Facebook **no ejecutan JavaScript**: al compartir un producto se ve el título y la descripción generales de ANNYS, **sin la foto del producto**. No hay `robots.txt` ni `sitemap.xml` | Compartir enlaces queda pobre |
| D7-09 | **Fotos de productos inactivos.** El bucket es público (lo normal para una tienda). Si alguien ya tiene la dirección exacta de una foto, la sigue viendo aunque el producto se desactive. No se pueden listar (el público no tiene permiso de listado) y cada dirección lleva un código aleatorio imposible de adivinar | Bajo. Hacer el bucket privado exigiría enlaces firmados y empeoraría la velocidad: **no se recomienda** |
| D7-10 | No hay foto de perfil del vendedor (no existe esa columna) | Se muestra la inicial del nombre, como hoy. Agregar foto de perfil sería un cambio de base y de Storage: propuesta aparte, no incluida |
| D7-11 | En la réplica, Even no tiene WhatsApp registrado. Sirve para probar el caso «sin WhatsApp». Hay que confirmar los números reales de producción | Prueba |

Para revisar D7-01 en producción, ejecuta esta consulta de solo lectura en el SQL Editor. No cambia nada:

```sql
select full_name, role, active, whatsapp_number,
       whatsapp_number ~ '^5939[0-9]{8}$' as formato_ecuador_ok
from public.profiles
where role in ('admin','seller')
order by full_name;
```

## 4. Propuesta

### Sin cambios en la base (solo frontend)

| Id | Cambio |
|---|---|
| P7-01 | **WhatsApp correcto siempre.** Normalizar el número antes de armar el enlace: `0991234567` y `991234567` pasan a `593991234567`; `5939XXXXXXXX` se usa tal cual. Si el número no es válido, no se abre un enlace roto: se muestra «Este vendedor aún no tiene WhatsApp registrado». En «Mi perfil» y en «Equipo» el número se valida y se guarda ya en formato `593…`. El número **siempre** sale del vendedor dueño del producto (la vista lo une por `seller_id`); nunca va escrito en el código |
| P7-02 | **Mensaje con el formato pedido**, armado con datos reales y codificado para URL: «Hola, vi este producto en ANNYS y quisiera más información: / Producto: … / Precio: … / Enlace: … / ¿Me puedes ayudar con más información?» |
| P7-03 | Búsqueda por **nombre y descripción** a la vez (con caracteres especiales escapados) |
| P7-04 | Filtros nuevos: **precio mínimo y máximo**, **disponibilidad**, orden por **nombre (A–Z)** y botón **«Limpiar filtros»**. Todo queda en la dirección, así se puede compartir una búsqueda |
| P7-05 | Tarjeta con **descripción breve** (2 líneas) y etiqueta **Disponible / Agotado**. Las fotos mantienen la proporción cuadrada y cargan en diferido |
| P7-06 | Agotados (según tu decisión): por defecto ocultos; con el filtro «Incluir agotados» aparecen marcados **Agotado**, sin presentarse como disponibles, y con el botón «Preguntar por disponibilidad». Su enlace directo muestra la ficha marcada «Agotado» en lugar de «no disponible». Los inactivos siguen **sin existir** para el público |
| P7-08a | SEO dentro de la app: título, descripción y enlace canónico por producto y por página, `robots.txt`, y los datos del producto en formato schema.org (`Product`), que Google sí lee |
| P7-09 | Portada: sección **«Nuestros vendedores»** (nombre y qué ofrece cada uno, con enlace a sus productos) y bloque breve **«Sobre ANNYS»**. Si no hay destacados, se muestran los recientes con un texto apropiado, sin inventar promociones |

### Con cambio en la base (necesita tu aprobación)

**P7-07 · Vista `public_seller_contacts` más limitada.** Paquete `05_aplicar_fase7_catalogo.sql`, que reemplaza la vista sin borrar datos:
- Mismo nombre y mismas columnas (`id`, `full_name`, `whatsapp_number`), más una columna nueva `categories`
  (las categorías que el vendedor ofrece en el catálogo).
- **Solo vendedores con al menos un producto publicado.** Quien no vende no aparece y su WhatsApp no se entrega.
- No se tocan tablas, RLS ni otros permisos. Se puede revertir con la definición actual.

### Propuesta aparte por arquitectura (D7-08)

**P7-08b · Vista previa al compartir (Open Graph) en Vercel.** Un archivo `middleware.js` de Vercel, que funciona
con Vite sin cambiar de framework:
- Al pedir `/producto/:id`, consulta el producto en la vista pública con la clave publishable y escribe en la
  página el título, la descripción, el precio y **la foto del producto**.
- Así, al pegar el enlace en WhatsApp o Facebook se ve la tarjeta del producto.
- No usa claves secretas.
- Limitaciones:
  - Funciona solo en el sitio publicado en Vercel. En `npm run dev` no se ve.
  - Probaré su lógica con una simulación local, pero la prueba real se hace tras publicar.
  - No es SEO avanzado completo (no hay renderizado en servidor de toda la página). No lo presentaré como tal.

## 5. Decisión que necesito

¿Apruebas la propuesta? La opción recomendada incluye P7-01 a P7-09, con la vista limitada (P7-07) y la vista
previa en Vercel (P7-08b). Las otras opciones quitan una pieza.

## 6. Pruebas previstas (tras aprobar)

- **Cliente público** (sin sesión): portada, categorías, búsqueda por nombre y descripción, filtros combinados,
  orden, limpiar filtros, paginación, detalle, galería, compartir enlace.
- **Vendedores:** sus publicados aparecen y sus inactivos no; el enlace de WhatsApp de cada producto lleva al
  número de su dueño (Daniel, Any y Even); hay un caso sin WhatsApp.
- **Seguridad:** respuestas de red del navegador revisadas en busca de `cost_price`, `email`, `stock` y claves;
  consultas anónimas directas a tablas privadas; la vista nueva devuelve solo vendedores con productos.
- **WhatsApp:** número correcto, mensaje con el formato pedido, número mal guardado (`09…`) corregido, y abrir
  WhatsApp no crea ninguna venta (se cuenta `sales` antes y después).
- **Celular:** 390 px sin desbordes. **Regresión:** Fases 3 a 6.

Se documentará qué se ejecutó de verdad y qué queda pendiente para producción.
