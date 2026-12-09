# ANNYS · Variables de entorno

Revisado en la Fase 11 buscando `import.meta.env` y `process.env` en todo el código. **Solo existen 2 variables.**

| Variable | Dónde se usa | Ejemplo | Secreta |
|---|---|---|---|
| `VITE_SUPABASE_URL` | `src/config/env.js` (navegador) · `middleware.js` (Vercel, vista previa al compartir) | `https://abcd1234.supabase.co` | No |
| `VITE_SUPABASE_ANON_KEY` | igual | `sb_publishable_…` (o la clave `anon` antigua) | No |

## Por qué no son secretas

Vite copia las variables `VITE_*` dentro del JavaScript que descarga el navegador: cualquiera puede verlas.
Por eso solo van aquí datos **públicos**. La protección real de los datos está en la base (RLS) y en las funciones
seguras de Supabase, que se probaron en las fases 2–9.

## Lo que NUNCA va en estas variables ni en el código

- La clave `service_role` / `sb_secret_…` de Supabase.
- Contraseñas de base de datos, claves de OpenAI u otras claves privadas.

Si alguna vez se necesita una clave secreta (por ejemplo, para reactivar la IA), va en los **secretos de Supabase**
(`supabase secrets set`) o en una variable de Vercel **sin** el prefijo `VITE_`, y solo la usa código de servidor.

## Dónde se configuran

| Lugar | Archivo / pantalla | Notas |
|---|---|---|
| Tu equipo | `.env.local` en la raíz (copia de `.env.example`) | Está en `.gitignore`: no se sube a GitHub |
| Vercel | *Project → Settings → Environment Variables* | Marcar *Production* y *Preview*. Tras cambiarlas: *Redeploy* |
| GitHub | — | No se guardan variables en GitHub |

## Comprobaciones

- Si faltan o tienen el valor de ejemplo, la app muestra el aviso "Supabase no configurado" (`supabaseConfigurado` en `src/config/env.js`).
- `middleware.js` sin variables simplemente no interviene (los enlaces compartidos muestran la vista previa general).
- Para confirmar que una variable llegó a Vercel: *Deployments → (último) → Building* no muestra valores, pero si la
  portada carga productos, las dos están bien.

## Variables que no se usan (no crearlas)

`SUPABASE_SERVICE_ROLE_KEY`, `OPENAI_API_KEY`, `VITE_OPENAI_…`: no existen en el código publicado. La función de IA
(Fase 10, apagada) usa secretos de Supabase, nunca variables de Vercel.
