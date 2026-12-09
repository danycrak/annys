# ANNYS · Checklist de publicación (Fase 11)

Marca cada casilla al hacerla. Pasos con detalle en `DOCUMENTACION_DESPLIEGUE.md`.

## A. Antes de subir (en tu equipo)
- [ ] `npm install`, `npm run lint` y `npm run build` sin errores
- [ ] Git instalado y configurado (`git --version`)
- [ ] `git check-ignore -v .env.local` muestra la regla del `.gitignore`
- [ ] `git status` no lista `.env.local`, `node_modules` ni `dist`
- [ ] Primer commit hecho

## B. GitHub
- [ ] Repositorio **privado** `danycrak/annys` creado sin README
- [ ] `git push -u origin main` terminado
- [ ] En github.com no aparecen `.env.local` ni `node_modules`

## C. Vercel (Hobby)
- [ ] Proyecto importado desde GitHub, preset **Vite**, salida `dist`
- [ ] 2 variables: `VITE_SUPABASE_URL` y `VITE_SUPABASE_ANON_KEY` (publishable). Ninguna otra
- [ ] Primer despliegue en estado **Ready**
- [ ] URL pública anotada: `https://______________________.vercel.app`

## D. Supabase
- [ ] Site URL = URL pública
- [ ] Redirect URLs: URL pública `/**` y `http://localhost:5173/**`
- [ ] *Allow new users to sign up* apagado
- [ ] Daniel tiene WhatsApp en su perfil (`/perfil`)
- [ ] No quedan productos o categorías de prueba activos

## E. Pruebas reales
- [ ] Todas las pruebas de `PRUEBAS_PRODUCCION.md` hechas y anotadas

## F. Seguridad
- [ ] La clave `service_role` / `sb_secret_…` no está en Vercel, GitHub ni en el código
- [ ] RLS sin cambios (no se desactivó nada)
- [ ] Cabeceras de seguridad presentes (prueba P-19)
- [ ] `/diagnostico` y `/guia-de-estilo` dan 404 en la web publicada

## G. Pendientes conocidos (no bloquean)
- [ ] Pasar Vercel a **Pro** antes de anunciar la tienda (uso comercial)
- [ ] SMTP propio para que Any y Even puedan recuperar su contraseña por correo (requiere dominio)
- [ ] Dominio propio (opcional; lo compras tú)
- [ ] Decidir plan de Supabase (el gratuito se pausa tras 7 días sin visitas)
- [ ] IA (Fase 10) apagada; se reactiva solo si lo decides
