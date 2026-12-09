# ANNYS · Despliegue en Vercel (Fase 11)

Guía paso a paso para publicar ANNYS. Todos los comandos se escriben en la **terminal de VS Code**
(PowerShell) con la carpeta `PROYECTO WEB ANNYS` abierta.

- Repositorio: **privado**, en la cuenta de GitHub `danycrak`, nombre sugerido `annys`.
- Hosting: **Vercel, plan Hobby** (gratis). Antes de anunciar la tienda conviene pasar a Pro (ver §7).
- Base de datos: la misma Supabase de producción. **No se cambia nada** de tablas, RLS ni Storage.
- La IA (Fase 10) está apagada y no se despliega.

## 1. Comprobar que todo compila en tu equipo

```powershell
npm install
npm run lint
npm run build
```

Debe terminar con `✓ built in …` y sin errores. La carpeta `dist/` que se crea no se sube (está en `.gitignore`).

## 2. Git (una sola vez)

```powershell
git --version
```

Si dice que no reconoce `git`, instálalo y **cierra y vuelve a abrir VS Code**:

```powershell
winget install --id Git.Git -e
```

Tu identidad (usa tu nombre y el correo de tu cuenta de GitHub):

```powershell
git config --global user.name "Tu Nombre"
git config --global user.email "tu-correo@ejemplo.com"
```

## 3. Primer commit

```powershell
git init -b main
git check-ignore -v .env.local
```

La segunda línea **debe** mostrar algo como `.gitignore:…:.env.*   .env.local`. Si no muestra nada, **detente** y avísame:
significaría que tu clave podría subirse.

```powershell
git add .
git status --short | Select-String "env|node_modules|dist"
```

Solo debe aparecer `.env.example`. Si aparece `.env.local`, `node_modules` o `dist`, **detente** y avísame.

```powershell
git commit -m "ANNYS: versión inicial para publicación (Fase 11)"
```

## 4. Crear el repositorio privado en GitHub y subir

1. Entra en <https://github.com/new> con la cuenta **danycrak**.
2. *Repository name*: `annys` · marca **Private** · **no** marques README, .gitignore ni licencia.
3. *Create repository*. Luego, en VS Code:

```powershell
git remote add origin https://github.com/danycrak/annys.git
git push -u origin main
```

La primera vez se abre el navegador para que autorices a Git con tu cuenta de GitHub (no se escribe ninguna
contraseña en la terminal). Al terminar, recarga la página del repositorio: deben verse `src/`, `supabase/`,
`package.json`, `vercel.json`, etc., y **no** `.env.local` ni `node_modules`.

Para subir cambios en el futuro:

```powershell
git add .
git commit -m "Describe el cambio"
git push
```

Cada `git push` a `main` vuelve a publicar la web automáticamente.

## 5. Importar en Vercel y primer despliegue

1. Entra en <https://vercel.com/signup> → **Continue with GitHub** (cuenta danycrak) → plan **Hobby**.
2. **Add New… → Project** → *Import Git Repository* → autoriza a Vercel a ver el repositorio `annys` → **Import**.
3. Revisa la configuración (ya viene de `vercel.json`, no hay que cambiar nada):

   | Campo | Valor |
   |---|---|
   | Framework Preset | Vite |
   | Root Directory | `./` |
   | Build Command | `npm run build` |
   | Output Directory | `dist` |
   | Install Command | `npm install` (por defecto) |

4. **Environment Variables**: agrega exactamente estas 2 (copia los valores de tu `.env.local`):

   | Name | Value |
   |---|---|
   | `VITE_SUPABASE_URL` | `https://….supabase.co` |
   | `VITE_SUPABASE_ANON_KEY` | `sb_publishable_…` |

   Déjalas para *Production* y *Preview*. **Nunca** pongas aquí la clave `service_role` / `sb_secret_…`.
5. **Deploy**. Tarda 1–2 minutos. Al terminar verás la URL pública, del tipo `https://annys-xxxx.vercel.app`.
   Puedes cambiar el nombre en *Settings → Domains* a `annys.vercel.app` (o similar) si está libre.

Si cambias una variable después, hay que volver a desplegar: *Deployments → ⋯ → Redeploy*.

## 6. Después del primer despliegue

1. Configurar Supabase con la URL pública: `DOCUMENTACION_PRODUCCION_SUPABASE.md`.
2. Hacer las pruebas: `PRUEBAS_PRODUCCION.md`.
3. Marcar la lista: `CHECKLIST_PUBLICACION.md`.

## 7. Plan de Vercel

Hobby es gratis y técnicamente funciona igual. Sus términos lo reservan para uso personal/no comercial, y Vercel
recomienda **Pro** (20 USD/mes) cuando el sitio promociona ventas de un negocio. Recomendación: pruebas en Hobby y
pasar a Pro (*Settings → Billing → Upgrade*) antes de anunciar la tienda. Se cambia sin volver a desplegar.

## 8. Dominio propio (opcional, no se compra nada ahora)

Cuando quieras `www.annys.ec` (o el que elijas):

1. Lo compras tú en un registrador (o en *Vercel → Domains → Buy*).
2. En Vercel: *Project → Settings → Domains → Add* → escribe el dominio → Vercel te muestra los registros DNS
   (normalmente un `A` para el dominio raíz y un `CNAME` para `www`). Los pones en tu registrador.
3. Vercel activa HTTPS solo (certificado automático) cuando el DNS propaga (minutos a 48 h).
4. En Supabase agrega el dominio nuevo al *Site URL* y a las *Redirect URLs* (`DOCUMENTACION_PRODUCCION_SUPABASE.md`).
5. Añade la imagen de portada para redes (`og:image`) en `index.html` con la URL definitiva.

## 9. Volver atrás si algo sale mal

*Vercel → Deployments* → elige el despliegue anterior que funcionaba → **⋯ → Promote to Production** (instantáneo,
sin tocar el código). Luego corriges en tu equipo y haces `git push`.

## 10. Qué cambió en el código en esta fase

| Archivo | Cambio | Motivo |
|---|---|---|
| `middleware.js` | Lee siempre `process.env`; la lógica pasa a `generarVistaPrevia(request, entorno)` | P11-01: Vercel pasa `context` como 2º argumento y la vista previa de WhatsApp nunca funcionaba |
| `src/routes/AppRouter.jsx` | `/diagnostico` y `/guia-de-estilo` solo con `npm run dev` | P11-07: páginas técnicas fuera de la web pública |
| `vercel.json` | Framework, build, salida, cabeceras de seguridad y caché larga de `/assets/*` | P11-08 |
| `.gitignore` | `supabase/.temp/`, `supabase/.branches/`, `*.pem`, `*.key`, `*.p12`, `.env*.bak`, `Thumbs.db` | P11-09 |
