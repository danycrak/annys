# ANNYS · Diagnóstico Fase 11 · Publicación web en Vercel

Fecha: 9-dic-2026 · Estado: **diagnóstico, sin cambios**. No se modificó ningún archivo del proyecto ni se publicó nada.

## 1. Resumen

El proyecto **está listo para publicarse con pocos cambios**. Compila sin errores ni advertencias, no tiene
vulnerabilidades conocidas en sus dependencias, la configuración de Vercel ya existe y el código publicado no
contiene claves secretas. Encontré **un error real** (la vista previa de productos al compartir por WhatsApp no
funcionaría en Vercel), **cuatro bloqueos de configuración** (no hay Git/GitHub, falta configurar las URL de
Supabase, el correo de recuperación no llega a Any/Even y el plan gratuito de Vercel no admite uso comercial)
y algunas mejoras menores.

## 2. Qué se revisó y cómo

| # | Punto pedido | Cómo se comprobó | Resultado |
|---|---|---|---|
| 1 | Estructura del proyecto | Listado de tu carpeta y de la copia de trabajo | ✅ Vite en la raíz: `index.html`, `src/`, `public/`, `supabase/`, `vercel.json`, `middleware.js` |
| 2 | package.json y scripts | Lectura del archivo | ✅ `dev`, `build` (`vite build`), `lint` (`oxlint`), `preview`. Node `^20.19.0 \|\| >=22.12.0` |
| 3 | Compilación | `npm run lint` y `npm run build` en la réplica (Node 22.23) | ✅ lint 0 avisos · build OK en 0,3 s · `dist/` 1,8 MB (JS principal 87 KB + React 258 KB + Supabase 219 KB, sin comprimir) |
| 4 | Rutas públicas y privadas | Lectura de `AppRouter.jsx` + prueba en navegador sobre el **build de producción** (`vite preview`) | ✅ 22/22 (ver §4) |
| 5 | Autenticación de los 3 usuarios | Mismo navegador contra la réplica local (Supabase Auth real, cuentas de prueba de Daniel, Any y Even) | ✅ cada uno entra a su panel, recarga sin perder sesión, admin/vendedor separados. **En producción aún no se ha probado desde una URL pública** |
| 6 | Conexión a Supabase | `src/lib/supabase.js` + `src/config/env.js` | ✅ un solo cliente, clave publishable, sesión persistente |
| 7 | Variables de entorno | Búsqueda de `import.meta.env` y `process.env` en todo el código | ✅ solo **2**: `VITE_SUPABASE_URL` y `VITE_SUPABASE_ANON_KEY` (ver §3) |
| 8 | RLS y permisos | Suites SQL de las fases 2–9 en la réplica (última corrida 9-dic: 81/83 F2 con los 2 fallos conocidos por datos, 40 F5, 52 F6, 65 F8, 47 F9) y tus corridas en producción (F8 65/65, F9 OK) | ✅ sin cambios de RLS en esta fase. No se necesita ningún permiso nuevo para publicar |
| 9 | Imágenes de Storage | Navegador: las fotos del producto se cargan desde el bucket público `product-images` | ✅ en réplica. En producción las confirmaste en la Fase 6 |
| 10 | Errores de consola y dependencias | Navegador (visitante + 3 usuarios) y `npm audit` / `npm outdated` | ✅ 0 errores de consola · 0 vulnerabilidades · solo parches menores disponibles (lucide-react 1.89, vite 8.4.2, oxlint 1.97) |

> No consulté tu base de producción desde aquí (mi entorno no se conecta a ella por seguridad). Las comprobaciones
> en producción quedan en `PRUEBAS_PRODUCCION.md` para hacerlas juntos sobre la URL de Vercel.

## 3. Variables de entorno (las únicas que usa el código)

| Variable | Dónde se usa | Valor | ¿Es secreta? |
|---|---|---|---|
| `VITE_SUPABASE_URL` | `src/config/env.js` (navegador) y `middleware.js` (Vercel) | `https://<tu-proyecto>.supabase.co` | No |
| `VITE_SUPABASE_ANON_KEY` | igual | tu clave **publishable** (`sb_publishable_…`), la misma de tu `.env.local` | No (es pública por diseño; RLS protege los datos) |

- Tu `.env.local` ya usa la clave publishable (lo comprobé mirando solo el prefijo, sin leer el valor completo). ✅
- La clave `service_role` / `sb_secret_…` **no aparece** en el código ni en el build. ✅
- La IA (Fase 10) está apagada: **no** hace falta ninguna variable de OpenAI para publicar.
- En Vercel ambas variables se cargan en *Production* y *Preview*. No hay que inventar otras.

## 4. Prueba del build de producción (réplica local, 9-dic)

`npm run build` → `vite preview` → navegador automático (Chrome):

- Visitante: portada, catálogo (10 productos), **enlace directo a `/producto/:id` y recarga** (comprueba la regla SPA), fotos cargadas, `/panel/ventas` sin sesión → login, ruta inexistente → página 404 propia, 0 errores de consola.
- Daniel (admin), Any y Even (vendedores): login → su panel, recarga de `/panel/informes` sin perder la sesión, `/admin/equipo` permitido solo a Daniel, `/panel/ia` oculta, 0 errores de consola.

**Resultado: 22/22.** Script: `/tmp/f11/smoke.cjs` (fuera del proyecto).

## 5. Problemas encontrados

### P11-01 · ERROR · La vista previa al compartir productos no funcionaría en Vercel
`middleware.js` (Fase 7) recibe las variables así: `middleware(request, entorno = process.env)`. Según la
[documentación de Vercel](https://vercel.com/docs/routing-middleware/js-reference), Vercel llama a la función con un
**segundo argumento `context`** (con `waitUntil`). Entonces `entorno` deja de ser `process.env`, no encuentra la URL
ni la clave y **no hace nada**. Lo reproduje: sin segundo argumento consulta Supabase; con el `context` de Vercel, no.
No rompe nada (cae a la página normal), pero WhatsApp/Facebook mostrarían la vista previa genérica en lugar de la
foto y precio del producto.
**Acción:** leer siempre `process.env` y dejar el parámetro de pruebas aparte. Cambio de 3 líneas + volver a pasar
sus 12 pruebas.

### P11-02 · BLOQUEO · El proyecto no está en Git ni en GitHub
Tu carpeta no tiene `.git` ni repositorio remoto. Vercel necesita un repositorio de GitHub para los despliegues
automáticos.
**Acción:** crear un repositorio **privado** (contiene el esquema de la base, los scripts de auditoría y los UUID de
los usuarios; no son claves, pero no conviene publicarlos), primer commit desde tu VS Code y conectarlo a Vercel.
Te daré los comandos exactos. Puedo crear el repositorio vacío en tu cuenta de GitHub si me lo autorizas.

### P11-03 · BLOQUEO · Supabase no conoce la URL pública
Hoy el *Site URL* y las *Redirect URLs* de Supabase Auth apuntan (o deberían apuntar) a `http://localhost:5173`.
La recuperación de contraseña usa `window.location.origin + /restablecer-password`, así que el enlace del correo
fallaría desde la web publicada.
**Acción (en Supabase → Authentication → URL Configuration, después del primer despliegue):**
Site URL = `https://<tu-proyecto>.vercel.app`; Redirect URLs = `https://<tu-proyecto>.vercel.app/**` y
`http://localhost:5173/**` (para seguir desarrollando). No se toca RLS ni ninguna tabla.

### P11-04 · BLOQUEO PARCIAL · Any y Even no recibirán el correo de recuperación
El correo integrado de Supabase solo envía a miembros del equipo de tu organización de Supabase (y con un límite
muy bajo por hora). Daniel sí lo recibe; Any y Even no. El login normal sí funciona para los tres.
**Opciones:** (a) publicar así y que Daniel cambie las contraseñas desde el panel de Supabase cuando haga falta;
(b) configurar un SMTP propio (por ejemplo Resend o Brevo, con plan gratuito) en Supabase → Authentication → SMTP.
Recomiendo (a) para publicar ya y (b) antes de abrir a más vendedores.

### P11-05 · DECISIÓN · El plan gratuito de Vercel (Hobby) es para uso no comercial
ANNYS vende productos, y el personal de Vercel considera "uso comercial" un sitio que promociona ventas de un
negocio; en ese caso recomiendan el plan **Pro (20 USD/mes por miembro)**
([foro de Vercel](https://community.vercel.com/t/fair-use-of-the-hobby-plan/2725), [planes](https://vercel.com/docs/plans/hobby)).
Técnicamente todo funciona igual en Hobby; la diferencia es de términos de uso y soporte.
**Acción:** decides tú. Puedes empezar en Hobby para las pruebas y pasar a Pro (hay prueba gratuita) antes de
anunciar la tienda.

### P11-06 · AVISO · Supabase gratuito pausa el proyecto tras 7 días sin actividad
Si la tienda pasa una semana sin visitas, Supabase la pausa y el catálogo deja de cargar hasta que la reanudes desde
el panel (los datos no se pierden). Te avisan por correo antes
([Supabase](https://supabase.com/docs/guides/platform/free-project-pausing)).
**Acción:** con tráfico normal no ocurre. Si quieres evitarlo del todo, el plan Pro de Supabase (25 USD/mes) no pausa.
No hago nada aquí sin tu decisión.

### P11-07 · MENOR · Páginas internas visibles en producción
`/diagnostico` (prueba de conexión) y `/guia-de-estilo` (muestras de diseño) son públicas. No muestran datos
privados (el diagnóstico solo confirma que la información privada está protegida) y `robots.txt` ya las excluye
de Google, pero no aportan nada al cliente.
**Acción recomendada:** mostrarlas solo en desarrollo (`npm run dev`); en la web publicada darían 404.

### P11-08 · MENOR · Faltan cabeceras de seguridad
`vercel.json` solo tiene la regla SPA. **Acción:** añadir cabeceras estándar (sin romper nada):
`X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`,
`X-Frame-Options: DENY`, `Permissions-Policy: camera=(), microphone=(), geolocation=()` y caché larga para
`/assets/*` (archivos con hash). Una política CSP completa la dejo como mejora posterior porque es fácil que bloquee
fotos o fuentes si se hace con prisa.

### P11-09 · MENOR · .gitignore
Ya excluye `node_modules`, `dist`, `.env`, `.env.*` (con `.env.local`), `*.local` y `.vercel`. ✅
**Acción:** añadir `supabase/.temp/`, `supabase/.branches/`, `*.pem`, `*.key`, `.env*.bak` y `Thumbs.db` por si acaso.
`package-lock.json` **sí** debe subirse (Vercel lo usa para instalar lo mismo que tú); el tuyo de Windows ya incluye
los binarios de Linux que necesita Vercel (lo comprobé).

### P11-10 · MENOR · Datos pendientes que verá el público
- Daniel no tiene WhatsApp en su perfil: sus productos no mostrarían botón de contacto. Agrégalo en `/perfil`.
- Revisa que no queden productos o categorías de prueba activos en producción (las suites SQL se revierten solas,
  pero lo que hayas creado a mano para probar sí queda). Se desactivan desde el panel; no hay que borrar nada.
- La portada no tiene imagen para la vista previa en redes (`og:image`) porque necesita la URL definitiva. Se añade
  cuando tengamos el dominio.

### P11-11 · INFO · Pruebas de Fase 3 sin confirmar
Las pruebas 6 (recuperar contraseña por correo) y 7 (editar perfil) de `PRUEBAS_FASE_3.md` siguen sin confirmar.
Las incluiré en `PRUEBAS_PRODUCCION.md` para hacerlas ya sobre la web publicada.

## 6. Lo que NO hace falta cambiar

- Base de datos, RLS, políticas, Storage: **sin cambios**. No se desactiva RLS ni se dan permisos generales.
- `vercel.json` ya tiene la regla SPA correcta (`/(.*)` → `/index.html`; Vercel sirve primero los archivos reales).
- Vite se detecta solo: Build `npm run build`, Output `dist`, Install `npm install`.
- La IA queda apagada y no se despliega la Edge Function.
- No se compra dominio: se publica en `https://<nombre>.vercel.app`. En `DOCUMENTACION_DESPLIEGUE.md` explicaré
  cómo conectar uno propio más adelante (lo decides y lo compras tú).

## 7. Plan propuesto tras tu aprobación

1. **Código (yo, en la réplica, con pruebas):** P11-01, P11-07, P11-08, P11-09. Volver a pasar lint, build, prueba
   del build (22) y regresión e2e F3–F9.
2. **Documentos:** `DOCUMENTACION_DESPLIEGUE.md`, `DOCUMENTACION_VARIABLES_ENTORNO.md`,
   `DOCUMENTACION_PRODUCCION_SUPABASE.md`, `CHECKLIST_PUBLICACION.md`, `PRUEBAS_PRODUCCION.md` y `AVANCE.md`.
3. **Tú, con comandos exactos para VS Code:** Git + primer commit, repositorio privado en GitHub, importar en Vercel,
   cargar las 2 variables, primer despliegue.
4. **Tú, en Supabase:** Site URL y Redirect URLs (P11-03).
5. **Juntos:** pruebas reales en la URL pública con Daniel, Any, Even y un cliente sin cuenta (catálogo, WhatsApp,
   vista previa al compartir, venta, gasto, informes, recarga de páginas, móvil).
6. Entrega: URL pública, estado del despliegue, pruebas ejecutadas, problemas y pendientes. No paso a la Fase 12.

## 8. Decisiones que necesito

1. Aprobar el plan (P11-01, 07, 08, 09 + documentos).
2. Plan de Vercel: Hobby para empezar o Pro desde el inicio (P11-05).
3. Correo de recuperación: publicar sin SMTP propio o configurarlo antes (P11-04).
4. ¿Creo yo el repositorio privado vacío en tu GitHub, o lo creas tú?
