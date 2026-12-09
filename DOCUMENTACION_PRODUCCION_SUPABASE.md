# ANNYS · Supabase en producción (Fase 11)

Ajustes que se hacen **en el panel de Supabase** después del primer despliegue en Vercel. No se toca ninguna tabla,
política RLS, función ni bucket. No se desactiva RLS ni se dan permisos generales.

## 1. URL de la web (obligatorio)

*Authentication → URL Configuration*

| Campo | Valor |
|---|---|
| Site URL | `https://<tu-proyecto>.vercel.app` (la URL que te dio Vercel) |
| Redirect URLs | `https://<tu-proyecto>.vercel.app/**` |
| | `http://localhost:5173/**` (para seguir trabajando en tu equipo) |

Por qué: el correo de "recuperar contraseña" lleva a `<origen>/restablecer-password`. Si el origen no está en la
lista, Supabase envía a la Site URL y el cambio de contraseña falla.

Cuando tengas dominio propio, agrega también `https://www.tu-dominio/**` y cambia la Site URL a ese dominio.

Opcional: si vas a iniciar sesión en despliegues de prueba (*Preview*), agrega también su dirección con `*`
(por ejemplo `https://annys-*.vercel.app/**`; copia el formato exacto que Vercel muestra en *Deployments*).

## 2. Registro público apagado (verificar)

*Authentication → Sign In / Providers → Email*: **Allow new users to sign up = apagado**.
Los usuarios los crea Daniel desde *Authentication → Users → Add user*; nacen como vendedor inactivo y se activan en
`/admin/equipo`. Con la web pública, dejar el registro abierto permitiría crear cuentas basura (inactivas, sin acceso,
pero innecesarias).

## 3. Correo de recuperación (decidido: publicar sin SMTP propio por ahora)

- El correo integrado de Supabase **solo envía a miembros del equipo de tu organización** de Supabase y con un límite
  bajo por hora. Daniel lo recibe; **Any y Even no**.
- Mientras tanto, **la recuperación por correo no está disponible para Any y Even**. Que guarden bien su
  contraseña y la cambien cuando quieran en `/perfil` (con la sesión abierta, no necesita correo). No las agregues
  como miembros de tu organización de Supabase para que reciban el correo: verían todo el panel de la base.
- Cuando quieras activarlo para todos: crea una cuenta gratuita en un servicio SMTP (Resend o Brevo), verifica tu
  dominio de correo y ponlo en *Authentication → Emails → SMTP Settings*. Requiere un dominio propio.

## 4. Plan gratuito: pausa por inactividad

Supabase gratuito **pausa el proyecto tras 7 días sin actividad** (te avisa por correo antes). Con visitas normales no
pasa. Si ocurre: *Dashboard → proyecto → Resume project*; los datos no se pierden. Para que no pase nunca: plan Pro
(25 USD/mes). Decisión pendiente, sin urgencia.

## 5. Seguridad que ya está activa (no cambiar)

- RLS activo en todas las tablas; el público solo lee las vistas `catalog_*` y `public_seller_contacts`.
- Costos, ventas, gastos, cierres e informes: solo el dueño y el admin (pruebas SQL F2–F9 en producción).
- Bucket `product-images`: lectura pública, escritura solo del vendedor en su carpeta `{seller_id}/…`.
- La clave secreta no está en el código ni en Vercel.

## 6. Monitoreo recomendado (gratis)

| Qué | Dónde |
|---|---|
| Errores de la base / API | Supabase → *Logs → API / Postgres* |
| Avisos de seguridad y rendimiento | Supabase → *Advisors → Security / Performance* (revisar 1 vez al mes) |
| Uso del plan gratuito | Supabase → *Settings → Usage* |
| Copias de seguridad | Revisa qué ofrece tu plan en *Database → Backups*. Recomendado además: exportar una copia al mes (te daré el comando cuando vinculemos la CLI) |
| Despliegues y errores de la web | Vercel → *Deployments* y *Logs* |
| Visitas | Vercel → *Analytics* (activar; gratis hasta 50 000 eventos/mes) |
