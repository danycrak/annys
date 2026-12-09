# Autenticación y control de acceso · ANNYS (Fase 3)

## 1. Resumen

- Inicio de sesión con **correo y contraseña** (Supabase Auth). No hay registro público: el
  administrador crea las cuentas en Supabase.
- La sesión la guarda y renueva **supabase-js** (`persistSession`, `autoRefreshToken`). La app no
  guarda contraseñas ni tokens por su cuenta.
- El **rol** se lee siempre de `public.profiles` con la sesión del usuario (RLS). Nunca se toma de
  datos del navegador.
- Las rutas privadas se protegen en React **y** la seguridad real sigue en Supabase (RLS, permisos
  por columna y triggers de la Fase 2).

## 2. Archivos

| Archivo | Función |
|---|---|
| `src/lib/supabase.js` | Cliente único (sin cambios en esta fase) |
| `src/services/authService.js` | `getSession`, `onAuthStateChange`, `signIn` (`signInWithPassword`), `signOut`, `requestPasswordReset` (`resetPasswordForEmail`), `updatePassword` (`updateUser`), `authErrorMessage` |
| `src/services/profileService.js` | `getMyProfile`, `updateMyProfile` (solo nombre, teléfono y WhatsApp) |
| `src/services/dashboardService.js` | Resumen del mes y equipo para los paneles (filtrado por RLS) |
| `src/context/authContextInstance.js` | El objeto de contexto |
| `src/context/AuthContext.jsx` | `AuthProvider`: sesión, usuario, perfil, rol, estado y acciones |
| `src/hooks/useAuth.js` | `useAuth()` para leer el contexto |
| `src/components/auth/ProtectedRoute.jsx` | Protección por sesión, perfil activo y rol |
| `src/components/auth/LoadingScreen.jsx` | Indicador de carga |
| `src/layouts/PanelLayout.jsx` | Área privada: menú lateral (cajón en móvil), usuario, rol, cerrar sesión |
| `src/pages/auth/Login.jsx` | Iniciar sesión |
| `src/pages/auth/ForgotPassword.jsx` | Pedir correo de recuperación |
| `src/pages/auth/ResetPassword.jsx` | Nueva contraseña desde el enlace |
| `src/pages/auth/AccessDenied.jsx`, `InactiveAccount.jsx` | Mensajes de acceso |
| `src/pages/auth/AuthLayout.jsx`, `Alert.jsx`, `PasswordField.jsx`, `validation.js`, `AuthPages.css` | Piezas compartidas |
| `src/pages/admin/AdminDashboard.jsx` | Panel del administrador |
| `src/pages/seller/SellerDashboard.jsx` | Panel del vendedor |
| `src/pages/profile/Profile.jsx` | Perfil y cambio de contraseña |
| `src/routes/paths.js`, `src/routes/AppRouter.jsx` | Rutas |
| `supabase/migrations/20261207110000_validar_telefonos.sql` | P3-01: formato de teléfono y WhatsApp |

## 3. Rutas

| Ruta | Quién | Comportamiento |
|---|---|---|
| `/`, `/guia-de-estilo`, `/diagnostico` | Todos | Públicas |
| `/login` | Todos | Con sesión activa redirige al panel |
| `/recuperar-password` | Todos | Siempre muestra el mismo mensaje (no revela si el correo existe) |
| `/restablecer-password` | Quien llega desde el enlace del correo | Sin sesión de recuperación muestra "enlace no válido" |
| `/admin` | Solo `admin` activo | Un vendedor que escribe la dirección va a `/acceso-denegado` |
| `/seller` | `seller` y `admin` activos | Daniel también vende: su panel de vendedor se llama "Mi tienda" |
| `/perfil` | Cualquier usuario activo | Datos propios |
| `/acceso-denegado`, `/cuenta-inactiva` | — | Mensajes |

Después del login: `admin` → `/admin`, `seller` → `/seller`. Si alguien abrió una ruta privada sin
sesión, tras el login vuelve a ella (salvo `/admin` para un vendedor).

## 4. Estados de `useAuth()`

| `status` | Significado | Qué ve el usuario |
|---|---|---|
| `cargando` | Comprobando la sesión o leyendo el perfil | Indicador de carga (no parpadea el login al recargar) |
| `sin-sesion` | Nadie conectado | Rutas privadas → `/login` |
| `sin-perfil` | Sesión sin fila en `profiles` | `/cuenta-inactiva` |
| `inactivo` | `profiles.active = false` | `/cuenta-inactiva` |
| `error` | No se pudo leer el perfil | Mensaje con "Reintentar" |
| `activo` | Puede entrar a su panel | Panel según su rol |

También expone: `session`, `user`, `profile`, `role`, `isAuthenticated`, `isAdmin`, `loading`,
`passwordRecovery`, `signIn`, `signOut`, `refreshProfile`, `setProfile`, `requestPasswordReset`,
`updatePassword`.

Detalles:
- `onAuthStateChange` solo actualiza el estado; el perfil se lee fuera del callback (evita el
  bloqueo conocido de supabase-js).
- El perfil se vuelve a leer al volver a la pestaña: si el admin desactiva a alguien, pierde el
  acceso al volver o recargar (y RLS ya le bloquea los datos al instante).

## 5. Seguridad

| Regla | Cómo se cumple |
|---|---|
| Nunca `service_role` en el frontend | Solo `VITE_SUPABASE_ANON_KEY` (pública por diseño) |
| Nadie cambia su propio rol | Permisos por columna + trigger `profiles_protect_fields` (Fase 2). El formulario no muestra rol ni correo como editables. Probado manipulando la petición: rechazada |
| Rol desde el servidor | `getMyProfile()` con la sesión del usuario |
| Perfiles inactivos sin acceso | `ProtectedRoute` + política restrictiva de la Fase 2 |
| Datos de otros vendedores | RLS (pruebas 02–05 de la Fase 2) |
| Rutas privadas sin sesión | `ProtectedRoute` → `/login` |
| Errores sin datos sensibles | `authErrorMessage()` traduce códigos; nunca muestra el mensaje técnico |
| Recuperación sin revelar cuentas | Mismo mensaje exista o no el correo |
| Cerrar sesión | `signOut({ scope: 'local' })` borra la sesión del navegador; volver atrás no muestra el panel |

## 6. Configuración en el panel de Supabase

1. **Authentication → URL Configuration**
   - *Site URL*: `http://localhost:5173` (al publicar en Vercel, cambiar por el dominio).
   - *Redirect URLs*: `http://localhost:5173/restablecer-password` (y luego
     `https://TU-DOMINIO/restablecer-password`).
2. **Authentication → Sign In / Providers**: *Allow new users to sign up* apagado.
3. **Correo de recuperación**: el servicio por defecto de Supabase solo envía a miembros del equipo
   de la organización y con un límite bajo por hora. Para que lleguen a Any y Even hay que configurar
   un SMTP propio en **Authentication → Emails → SMTP Settings**. Mientras tanto, cada usuario puede
   cambiar su contraseña en **Mi perfil**, y Daniel puede hacerlo desde **Authentication → Users**.
4. **P3-01**: ejecutar `supabase/migrations/20261207110000_validar_telefonos.sql` en el SQL Editor.
   Al final muestra dos filas con `validada = true`. Si alguna sale `false`, hay un número guardado
   con formato antiguo: corrígelo desde **Mi perfil** y vuelve a ejecutar el archivo.

## 7. Cómo usarlo en los próximos módulos

```jsx
import { useAuth } from '@/hooks/useAuth.js'

const { profile, role, isAdmin } = useAuth()
// profile.id es el seller_id del usuario conectado
```

```jsx
// Nueva ruta solo para admin, dentro del PanelLayout en AppRouter.jsx
<Route element={<ProtectedRoute roles={['admin']} />}>
  <Route path="/admin/categorias" element={<Categorias />} />
</Route>
```
