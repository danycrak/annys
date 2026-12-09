# Proveedor de IA: OpenAI GPT-6 Luna (Fase 10)

Elegido por ti el 9-dic-2026. **ANNYS AI está apagada** (`IA_ACTIVA = false` en `src/config/funciones.js`). Estos pasos son para cuando decidas activarla: el paso 0 es cambiar ese valor a `true`.

| Dato | Valor (página oficial del modelo, consultada el 9-dic-2026) |
|---|---|
| Modelo | `gpt-6-luna` |
| Precio de entrada | 0,10 USD por millón de tokens (0,01 si está en caché) |
| Precio de salida | 0,50 USD por millón de tokens (incluye el razonamiento interno) |
| API usada | Responses (`/v1/responses`) con salida JSON estricta |
| Costo estimado | ≈ 1,3 USD al mes con uso intenso de los 3 usuarios; techo con los límites actuales ≈ 6 USD |

Fuente: https://developers.openai.com/api/docs/models/gpt-6-luna

## Paso a paso (lo haces tú; yo no veo ni pido la clave)

### 1. Cuenta y límite de gasto en OpenAI
1. Entra en https://platform.openai.com y crea la cuenta (o usa la que tengas).
2. **Billing**: añade un método de pago y un crédito pequeño (por ejemplo 5 USD).
3. **Limits**: pon un límite de gasto mensual (por ejemplo 10 USD) y un aviso al 50 %.
4. **API keys**: crea una clave de proyecto llamada `annys-ai`. Cópiala solo para el paso 2. No la pegues en el chat, en `.env.local` ni en GitHub.

### 2. Guardar la clave en Supabase
Supabase → tu proyecto → **Edge Functions** → **Secrets** → añade:

| Nombre | Valor |
|---|---|
| `OPENAI_API_KEY` | la clave de OpenAI |
| `ANNYS_AI_ALLOWED_ORIGINS` | `https://TU-DOMINIO.vercel.app,http://localhost:5173` (tus direcciones reales, separadas por comas) |

Opcionales: `ANNYS_AI_MODEL` (por defecto `gpt-6-luna`) y `ANNYS_AI_PRICE_INPUT`, `ANNYS_AI_PRICE_CACHED`, `ANNYS_AI_PRICE_OUTPUT`.

### 3. Aplicar la base de datos
1. Requisito: Fase 9 aplicada (`07_aplicar_fase9_reportes.sql` y `05_pruebas_fase9.sql` con 47 OK).
2. SQL Editor → pega `supabase/auditoria/08_aplicar_fase10_ia.sql` → Run → 7 filas con `ok = true`.
3. SQL Editor → pega `supabase/tests/06_pruebas_fase10.sql` → Run → `RESUMEN: 35 OK`.

### 4. Desplegar la función desde el Dashboard
1. Supabase → **Edge Functions** → **Deploy a new function** → **Via Editor**.
2. Nombre: `annys-ai` (exacto).
3. Borra el código de ejemplo y pega TODO `supabase/functions/annys-ai/index.ts`.
4. **Deploy function**.
5. Deja activado **Verify JWT** (exige sesión). Si al probar ves "Invalid JWT" aunque hayas iniciado sesión, desactívalo en los ajustes de la función: la propia función valida la sesión con Supabase Auth.

Guía oficial: https://supabase.com/docs/guides/functions/quickstart-dashboard

### 5. Probar
1. En VS Code: `npm run dev`, entra como Any → **ANNYS AI** → elige un mes con ventas → **Generar análisis**.
2. Comprueba: las cifras de la derecha coinciden con Informes; aparece "Generado el …"; el historial guarda el análisis.
3. Haz una pregunta en el chat.
4. Entra como Even y luego como Daniel. Even no debe ver nada de Any; Daniel debe poder elegir "Todos los vendedores".
5. En OpenAI → **Usage**, verás el consumo (céntimos).
6. Consumo en ANNYS: consulta de `DOCUMENTACION_ANNYS_AI.md` → Consumo.

## Si algo falla

| Mensaje en ANNYS AI | Causa probable |
|---|---|
| No se pudo contactar con ANNYS AI | la función no está desplegada o el nombre no es `annys-ai` |
| ANNYS AI todavía no está configurado | falta el secreto `OPENAI_API_KEY` |
| La clave del proveedor no es válida | clave mal copiada, revocada o sin crédito |
| El servicio de IA está saturado | límite de OpenAI; esperar unos minutos |
| Error de CORS en la consola del navegador | falta tu dominio en `ANNYS_AI_ALLOWED_ORIGINS` |

Registros: Supabase → Edge Functions → `annys-ai` → **Logs**. La función no registra datos del negocio, solo códigos de error.
