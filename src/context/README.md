# context/

Estado global compartido con React Context.

- `AuthContext.jsx`: `AuthProvider` con la sesión de Supabase, el perfil (`profiles`) y su rol
  (`admin` o `seller`). Se lee con `useAuth()` (`src/hooks/useAuth.js`).
- `authContextInstance.js`: el objeto de contexto (separado para que la recarga en caliente de Vite funcione).
- `ToastContext.jsx` + `toastContextInstance.js`: avisos breves (`useToast().avisar(texto, tono)`), Fase 4.

Detalle en `DOCUMENTACION_AUTENTICACION.md`.
