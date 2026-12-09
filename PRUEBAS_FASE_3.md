# Pruebas · Fase 3 · Autenticación y control de acceso

## 1. Ejecutadas por mí (entorno local, 7-dic-2026)

**Entorno:** copia local con **Supabase Auth real** (GoTrue v2.186 en contenedor), Postgres de
Supabase 17.6 con la línea base + correcciones de la Fase 2 + P3-01, PostgREST, un servidor de
correo de pruebas (Mailpit) y la app con `npm run dev`. Navegador Chrome automatizado (Playwright),
en escritorio (1280 px) y móvil (390 px).
**Cuentas:** de prueba con los mismos UUID y roles que Daniel, Any y Even (correos ficticios
`@annys.test`) más un usuario inactivo. **No se usaron las cuentas ni contraseñas reales.**

| # | Prueba | Resultado |
|---|---|---|
| 0a–0b | Sin sesión, `/admin` y `/seller` llevan a `/login` | ✅ |
| 0c | Validación de campos vacíos en el login | ✅ |
| 0d | Botón mostrar/ocultar contraseña | ✅ |
| 0e | Contraseña incorrecta: "Correo o contraseña incorrectos." | ✅ |
| 1a–1c | **Daniel** entra a `/admin`, ve a todo el equipo (4 perfiles) y su nombre y rol | ✅ |
| 1d | Daniel también entra a su panel de vendedor ("Mi tienda") | ✅ |
| 1e | Con sesión, `/login` redirige al panel | ✅ |
| 2a–2c | **Any** entra a `/seller`, no ve el enlace de admin y al escribir `/admin` ve "Acceso denegado" | ✅ |
| 3a–3c | **Even**: igual que Any | ✅ |
| 4a | Cerrar sesión lleva a `/login` | ✅ |
| 4b | Botón "atrás" del navegador (3 veces) no vuelve a mostrar el panel | ✅ |
| 4c | Tras cerrar sesión, `/seller` pide login | ✅ |
| 4d | No queda token en el navegador tras cerrar sesión | ✅ |
| 4e | La cabecera vuelve a mostrar "Ingresar" | ✅ |
| 5a | Recargar la página mantiene la sesión | ✅ |
| 5b | La sesión sirve en otra pestaña | ✅ |
| 5c | Tras login vuelve a la ruta que se quería abrir (`/perfil`) | ✅ |
| 6a | Correo no registrado: mismo mensaje (no revela cuentas) | ✅ |
| 6b | Llega el correo de recuperación con enlace | ✅ |
| 6c | El enlace abre `/restablecer-password` con el formulario | ✅ |
| 6d | Contraseñas distintas se rechazan | ✅ |
| 6e | Al guardar, vuelve a `/login` con aviso | ✅ |
| 6f–6g | La contraseña anterior deja de servir y la nueva funciona | ✅ |
| 6h | El mismo enlace no sirve dos veces | ✅ |
| 7a | El perfil muestra correo, rol y estado sin poder editarlos | ✅ |
| 7b | WhatsApp con formato incorrecto se rechaza en el formulario | ✅ |
| 7c–7d | Any guarda nombre, teléfono y WhatsApp; el nombre nuevo aparece en el panel | ✅ |
| 7e | Any intenta hacerse admin manipulando la petición: rechazado por la base | ✅ |
| 7f | La base rechaza un WhatsApp mal formado (P3-01, código 23514) | ✅ |
| 7g | Contraseña nueva demasiado corta se rechaza | ✅ |
| 8a–8b | Usuario con perfil inactivo no entra al panel (ni escribiendo `/seller`) | ✅ |
| 8c | Usuario desactivado durante su sesión pierde el acceso al recargar | ✅ |
| 8d | Un usuario nuevo creado en Auth recibe perfil `seller` inactivo (trigger de la Fase 2, con GoTrue real) | ✅ |
| 9a–9b | Móvil: el menú lateral se abre y no hay desbordamiento horizontal | ✅ |
| — | P3-01 con datos viejos mal formados: avisa y no rompe nada; con datos correctos queda validada | ✅ |
| — | Pruebas SQL de la Fase 2 después de P3-01 | ✅ 83 de 83 |
| — | `npm run lint` y `npm run build` | ✅ sin advertencias |

**Total navegador: 44 de 44.**

## 2. Con las cuentas reales (producción)

### Resultados registrados
| Fecha | Prueba | Resultado |
|---|---|---|
| 7-dic-2026 | Daniel: login con contraseña correcta → Panel administrativo; Equipo muestra Any, Daniel Armijos y Even, los tres activos (captura del equipo) | ✅ |
| 7-dic-2026 | Daniel: login con contraseña incorrecta es rechazado | ✅ (según el equipo) |

Pendientes: pruebas 2 a 7 (Any, Even, cierre de sesión, recarga, recuperación y perfil).

### Lista de pruebas

Antes: ejecuta `supabase/migrations/20261207110000_validar_telefonos.sql` en el SQL Editor y añade
`http://localhost:5173/restablecer-password` en **Authentication → URL Configuration → Redirect URLs**.
Luego `npm run dev`. Usa una ventana de incógnito para cada cuenta.

| # | Pasos | Resultado esperado | ✔ |
|---|---|---|---|
| 1 | Entra a `/login` con la cuenta de Daniel | Llega a **Panel administrativo**; la tabla Equipo muestra a Daniel, Any y Even | ✅ 7-dic |
| 2 | Cierra sesión. Entra con Any. Luego escribe `localhost:5173/admin` | Llega a **Mi panel**; en `/admin` ve **Acceso denegado** | ☐ |
| 3 | Lo mismo con Even | Igual que Any | ☐ |
| 4 | Con cualquier cuenta pulsa **Cerrar sesión** y luego escribe `/seller` | Vuelve a `/login` | ☐ |
| 5 | Inicia sesión y recarga la página (F5) | Sigue dentro del panel | ☐ |
| 6 | En `/login` pulsa **¿Olvidaste tu contraseña?** con el correo de Daniel; abre el enlace del correo y pon una nueva | Llega el correo; el enlace abre "Nueva contraseña"; después entras con la nueva | ☐ |
| 7 | En **Mi perfil** cambia teléfono y WhatsApp (solo números, ej. 593991234567) y guarda | "Datos guardados."; el rol sigue igual | ☐ |

Sobre la prueba 6: con el correo por defecto de Supabase solo llegará si el correo pertenece a un
miembro del equipo de tu organización en Supabase. Para Any y Even hace falta un SMTP propio (ver
`DOCUMENTACION_AUTENTICACION.md`, sección 6).
