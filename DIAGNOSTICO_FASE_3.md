# DIAGNÓSTICO · Fase 3 · Autenticación y control de acceso

> **Estado:** Etapas 1–3 (inspección, diagnóstico y propuesta). **No se ha modificado nada**
> todavía: la implementación espera tu autorización (Etapa 4).
> Fecha: 7 de diciembre de 2026.

## 1. Lo que ya existe (se reutiliza, no se duplica)

| Archivo | Estado | Qué haré |
|---|---|---|
| `src/lib/supabase.js` | Cliente único con `persistSession`, `autoRefreshToken`, `detectSessionInUrl` ya activos. Usa solo la clave anon | Se conserva tal cual. No hace falta tocarlo |
| `src/config/env.js` | Detecta si faltan las variables | Sin cambios |
| `src/App.jsx` | Solo `BrowserRouter` + `AppRouter`; comentario "aquí irán los proveedores" | Envolver con `AuthProvider` |
| `src/routes/AppRouter.jsx` | Rutas públicas con `PublicLayout`; comentario para rutas privadas | Añadir rutas de acceso y paneles protegidos |
| `src/routes/paths.js` | Rutas centralizadas | Añadir las nuevas rutas |
| `src/layouts/PublicLayout.jsx` | Cabecera + pie públicos | Sin cambios; se crea `PanelLayout.jsx` al lado |
| `src/components/layout/Header.jsx` | Menú Inicio / Guía de estilo | Añadir "Ingresar" o "Mi panel" según la sesión |
| `src/components/ui/Button.jsx`, `FormField.jsx` | Botón y campo con error ya diseñados | Se usan en los formularios |
| `src/components/layout/Logo.jsx` | Logo original | Se usa en el login (sin modificarlo) |
| `src/context/README.md` | Prevé `AuthContext.jsx` | Se crea ahí |
| `src/services/` | Única capa que llama a Supabase | Nuevos `authService.js` y `profileService.js` |
| `src/pages/DiagnosticsPage.jsx` (`/diagnostico`) | Pública, todo en verde | Se mantiene pública |

No existen todavía: contexto de sesión, pantallas de acceso, rutas protegidas, paneles ni perfil.

## 2. Base de datos: lo que ya resuelve la Fase 2

| Necesidad de la Fase 3 | Cómo está en la base |
|---|---|
| Leer el perfil propio | Política `profiles_authenticated_read`: cada uno lee el suyo; el admin, todos |
| Editar nombre, teléfono y WhatsApp | Permiso por columna `UPDATE (full_name, phone, whatsapp_number)` |
| Nadie se cambia el rol | Trigger `profiles_protect_fields`: solo un admin activo cambia `role`, `active` o `email`; siempre queda un admin (prueba 09, 83/83) |
| Perfil inactivo sin acceso | `current_user_role()` devuelve vacío y la política restrictiva bloquea los datos (prueba D01). El usuario inactivo **sí** puede leer su perfil, así la app puede decirle "cuenta inactiva" |
| Rol desde el servidor | La app leerá `profiles.role` con la sesión del usuario; nunca de datos del navegador |

**No encontré problemas de RLS que impidan la Fase 3.** Propongo un ajuste opcional:

| # | Hallazgo | Propuesta | Tipo |
|---|---|---|---|
| P3-01 | `phone` y `whatsapp_number` aceptan cualquier texto (hasta 30) | Validar en el formulario (solo dígitos, 8–15) y además una restricción `CHECK` en la base, añadida como `NOT VALID` para no afectar datos ya guardados | Migración incremental pequeña (opcional) |

## 3. Configuración de Supabase que necesita la Fase 3 (la haces tú en el panel)

1. **Authentication → URL Configuration**
   - *Site URL*: `http://localhost:5173` (cuando publiquemos en Vercel, se cambia a ese dominio).
   - *Redirect URLs*: añadir `http://localhost:5173/restablecer-password`.
   Sin esto, el enlace de recuperación no vuelve a la app.
2. **Correo de recuperación:** el servicio de correo que trae Supabase por defecto solo envía a
   direcciones de miembros del equipo de tu organización en Supabase y con un límite muy bajo por
   hora. Para que Any y Even reciban el correo hace falta un SMTP propio (por ejemplo Resend o
   Brevo, con plan gratuito) en **Authentication → Emails → SMTP Settings**. Mientras tanto,
   Daniel puede cambiar contraseñas desde **Authentication → Users**.
3. **Sign up** apagado (P19 de la Fase 2), si aún no lo hiciste.

## 4. Propuesta de implementación

### Archivos nuevos
```
src/context/AuthContext.jsx          Sesión, usuario, perfil, rol, estado, acciones
src/hooks/useAuth.js                 Acceso al contexto
src/services/authService.js          signInWithPassword, signOut, getSession,
                                     onAuthStateChange, resetPasswordForEmail, updateUser
src/services/profileService.js       Leer perfil propio, actualizar nombre/teléfono/WhatsApp
src/components/auth/ProtectedRoute.jsx  Sesión + perfil + activo + rol requerido
src/layouts/PanelLayout.jsx (+ .css) Panel privado: barra lateral (menú en móvil),
                                     usuario conectado, rol y "Cerrar sesión"
src/pages/auth/Login.jsx             Logo, correo, contraseña con mostrar/ocultar,
                                     validación, errores claros, indicador de carga
src/pages/auth/ForgotPassword.jsx    Solicitar el correo de recuperación
src/pages/auth/ResetPassword.jsx     Nueva contraseña desde el enlace de Supabase
src/pages/auth/AuthPages.css         Estilos compartidos de las tres pantallas
src/pages/auth/AccessDenied.jsx      "No tienes permiso" (vendedor que escribe /admin)
src/pages/auth/InactiveAccount.jsx   Cuenta sin perfil válido o inactiva
src/pages/admin/AdminDashboard.jsx   Panel del administrador (base para los módulos siguientes)
src/pages/seller/SellerDashboard.jsx Panel del vendedor (base para los módulos siguientes)
src/pages/profile/Profile.jsx        Ver datos; editar solo nombre, teléfono y WhatsApp
```

### Rutas
| Ruta | Acceso | Notas |
|---|---|---|
| `/`, `/guia-de-estilo`, `/diagnostico` | Público | Sin cambios |
| `/login` | Público | Con sesión activa redirige a su panel |
| `/recuperar-password` | Público | Siempre responde "si el correo existe, recibirás un enlace" (no revela qué correos existen) |
| `/restablecer-password` | Enlace de recuperación | Solo funciona con la sesión temporal que crea el enlace |
| `/admin` | Solo `admin` activo | Daniel |
| `/seller` | `seller` y `admin` activos | Daniel también vende: puede entrar a su propio panel de vendedor |
| `/perfil` | Cualquier usuario activo | Dentro del panel |
| `/acceso-denegado`, `/cuenta-inactiva` | Mensajes | — |

Después de iniciar sesión: `admin` → `/admin`; `seller` → `/seller`. Si alguien intentó abrir
una ruta privada sin sesión, después del login vuelve a esa ruta (si su rol lo permite).

### Cómo funciona la sesión
1. Al abrir la app, `getSession()` recupera la sesión que Supabase guarda de forma segura
   (no guardo tokens ni contraseñas por mi cuenta).
2. Con la sesión, se lee `profiles` del usuario (rol, activo, datos).
3. `onAuthStateChange` mantiene todo sincronizado (inicio, cierre, renovación del token,
   recuperación de contraseña). La lectura del perfil se hace fuera del callback para evitar el
   bloqueo conocido de supabase-js.
4. Mientras se comprueba, se muestra un indicador de carga, no la pantalla de login (evita
   "parpadeos" al recargar).
5. Si el perfil no existe o está inactivo, no entra al panel: ve "Cuenta inactiva" y puede cerrar sesión.
6. Cerrar sesión borra la sesión y lleva a `/login`; volver atrás no muestra el panel.

### Mensajes de error (sin datos sensibles)
| Caso | Mensaje |
|---|---|
| Credenciales incorrectas | "Correo o contraseña incorrectos." |
| Demasiados intentos | "Demasiados intentos. Espera unos minutos e inténtalo de nuevo." |
| Sin conexión | "No se pudo conectar. Revisa tu internet." |
| Enlace vencido | "El enlace ya no es válido. Solicita uno nuevo." |

### Pruebas (Etapa 6)
- **Las hago yo, en local:** compilación y lint; flujo completo contra una copia local de
  Supabase (Auth real de Supabase en contenedor si está disponible; si no, con usuarios de
  prueba), incluyendo vendedor que escribe `/admin`, cierre de sesión, recarga, perfil inactivo
  y edición de perfil sin poder cambiar el rol.
- **Las haces tú, con las cuentas reales** (no necesito contraseñas): pruebas 1 a 7 del prompt
  con Daniel, Any y Even, siguiendo una lista paso a paso en `PRUEBAS_FASE_3.md`.

### Documentación (Etapa 7)
`DOCUMENTACION_AUTENTICACION.md`, `PRUEBAS_FASE_3.md`, `AVANCE.md`, `ARQUITECTURA.md`, `REQUERIMIENTOS.md`.

## 5. Decisiones que necesito de ti
1. **Autorizar** la implementación descrita.
2. **P3-01** (validación de teléfono/WhatsApp también en la base): ¿sí o no?
3. **Correo de recuperación:** ¿configuras un SMTP propio ahora, o por ahora Daniel cambia las
   contraseñas desde el panel y la prueba 6 se hace solo con una cuenta del equipo?
