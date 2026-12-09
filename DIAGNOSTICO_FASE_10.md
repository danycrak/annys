# Diagnóstico Fase 10: ANNYS AI

Fecha: 9-dic-2026. Etapas 1 y 2 (diagnóstico y propuesta). **No se modificó código, tablas, funciones, políticas ni configuración de Supabase.**
La inspección se hizo en la réplica local, que tiene el esquema de producción con las Fases 2 a 9 aplicadas, y en `supabase/auditoria/resultado_inspeccion.json`.

> **Dependencia con la Fase 9.** ANNYS AI no calcula cifras: lee las que ya calculan en SQL `report_summary`, `report_series`, `report_products`, `report_expenses` y `report_sellers` (Fase 9).
> En producción esas funciones **todavía no existen** hasta que se aplique `supabase/auditoria/07_aplicar_fase9_reportes.sql` (y antes, el paquete 06 de la Fase 8, que ya está aplicado).
> Orden obligatorio: 07 aplicado y `05_pruebas_fase9.sql` con 47 OK, luego la Fase 10.

## 1. Lo que ya existe

### 1.1 Tabla `ai_insights` (creada antes del proyecto, 0 filas)

| Campo | Tipo | Nota |
|---|---|---|
| id | uuid | PK |
| seller_id | uuid, **nullable** | FK a profiles. Nulo = análisis consolidado |
| insight_type | varchar(50) | **sin CHECK**: acepta cualquier texto |
| title | varchar(180) | |
| description | text | sin límite de tamaño |
| priority | varchar(20) | CHECK low, normal, high, critical |
| data_reference | jsonb | default `{}` |
| generated_at | timestamptz | default now() |
| expires_at | timestamptz | nullable, nadie lo usa |
| is_read, is_dismissed | boolean | |

Índices en `generated_at` y `seller_id`. Sin trigger de auditoría.

Seguridad comprobada en la réplica:

| Elemento | Estado | Valoración |
|---|---|---|
| RLS lectura `ai_insights_owner_read` | dueño o admin | ✅ correcto. Las filas con seller_id nulo solo las ve el admin |
| RLS `ai_insights_owner_update` | dueño o admin | ✅ |
| RLS restrictiva `ai_insights_require_active_user` | exige perfil activo | ✅ (Fase 2) |
| GRANT a `authenticated` | SELECT, y UPDATE **solo** de `is_read`, `is_dismissed` | ✅ no se puede cambiar el texto ni el dueño |
| INSERT / DELETE | nadie | ✅ bueno: un usuario no puede fabricar "análisis de la IA". Hay que escribir desde el servidor |
| `anon` | sin permisos | ✅ |

### 1.2 Datos que la IA puede usar (todos ya protegidos por RLS)

| Fuente | Qué aporta | Riesgo de privacidad |
|---|---|---|
| `report_summary` | ventas, costo, utilidad, gastos, resultado, margen, cobrado, pendiente | bajo (cifras agregadas) |
| `report_series` | evolución por día o mes | bajo |
| `report_products` | unidades, ingreso, utilidad, stock, mínimo, días sin venta | bajo (nombre de producto) |
| `report_expenses` | gastos por categoría | bajo |
| `report_sellers` | comparativa (solo admin) | nombres de vendedores |
| `products` | stock, `minimum_stock`, `featured`, precio | bajo |
| `sales.customer_name`, `customer_phone`, `notes` | datos de clientes | **alto: no se envían nunca a la IA** |
| `expenses.notes`, `description` | texto libre | medio: se envían solo totales por categoría |

Todas las funciones `report_*` son SECURITY INVOKER y usan `report_scope`, así que un vendedor que pide datos de otro recibe 42501 (probado en la Fase 9, pruebas D01–D04).

### 1.3 Lo que falta

| # | Hallazgo | Gravedad |
|---|---|---|
| D10-01 | No hay ningún backend: el proyecto es React + Supabase, sin Edge Functions, sin `config.toml` ni CLI enlazada | bloqueante |
| D10-02 | `ai_insights` no guarda modelo, proveedor, versión del prompt, período analizado ni quién lo pidió: no se puede auditar ni reproducir | alto |
| D10-03 | No hay control de consumo: nada impide 1.000 llamadas seguidas (costo) | alto |
| D10-04 | `insight_type` sin lista cerrada y `description` sin límite | medio |
| D10-05 | `expires_at` sin uso: el historial crecería sin fin | bajo |
| D10-06 | Las cifras de producción dependen de la Fase 9 (ver la nota de arriba) | bloqueante temporal |
| D10-07 | Los nombres y descripciones de productos los escribe el vendedor y llegan al modelo: posible "inyección de instrucciones" | medio (la IA no tiene herramientas que escriban, ver §3.4) |
| D10-08 | Recuperar contraseña de Any/Even sigue sin SMTP propio (Fase 3). No bloquea la IA, pero conviene resolverlo antes de abrir más funciones a vendedoras | informativo |

## 2. Proveedores de IA y costos estimados

### 2.1 Precios (USD por millón de tokens, consultados el 9-dic-2026)

| Proveedor | Modelo | Entrada | Salida | Lote (−50 %) | Fuente |
|---|---|---|---|---|---|
| Anthropic | **Claude Haiku 5.5** | 0,10 | 0,50 | sí | tabla oficial de modelos de Anthropic (hasta 100K tokens por pedido) |
| Anthropic | Claude Sonnet 5.5 | 2,00 | 10,00 | sí | tabla oficial de Anthropic |
| Anthropic | Claude Opus 5.5 | 4,00 | 20,00 | sí | tabla oficial de Anthropic |
| OpenAI | GPT-6 Luna | 0,10 | 0,50 | sí | benchlm.ai (agregador, 6-dic) |
| OpenAI | GPT-5.4 mini | 0,75 | 4,50 | sí | benchlm.ai |
| Google | Gemini 3.5 Flash-Lite | 0,30 | 2,50 | sí | benchlm.ai |
| Google | Gemini 3.8 Flash | 0,75 → **1,50 desde 1-ene-2027** | 3,75 → **7,50** | sí | benchlm.ai |

Los precios de OpenAI y Google vienen de un agregador, no de la página oficial: hay que confirmarlos antes de elegir.
Supabase Edge Functions: el plan Free incluye 500.000 invocaciones al mes y el Pro 2 millones (docs de Supabase). ANNYS usaría unas pocas miles.

### 2.2 Supuestos del cálculo

- 3 usuarios (Daniel, Any, Even).
- Cada uno genera **30 análisis al mes** (≈ 6.000 tokens de entrada con cifras y ≈ 1.500 de salida).
- Cada uno envía **300 mensajes de chat al mes** (≈ 7.000 de entrada con contexto e historial y ≈ 500 de salida).
- Total mensual: ≈ 6,8 millones de tokens de entrada y ≈ 0,6 millones de salida. Al costo de salida se le suma un margen del 100 % por el razonamiento interno del modelo, que también se cobra.

### 2.3 Costo mensual estimado (uso intenso de los 3 usuarios)

| Modelo | Costo aprox. al mes | Comentario |
|---|---|---|
| **Claude Haiku 5.5** | **≈ 1,3 USD** | barato, buen español, suficiente para interpretar cifras ya calculadas |
| GPT-6 Luna | ≈ 1,3 USD | precio similar; confirmar en la página oficial |
| Gemini 3.5 Flash-Lite | ≈ 5 USD | |
| GPT-5.4 mini | ≈ 10 USD | |
| Gemini 3.8 Flash | ≈ 9,5 USD hoy, ≈ 19 USD desde enero | sube al doble el 1-ene-2027 |
| Claude Sonnet 5.5 | ≈ 26 USD (≈ 15 con caché de contexto) | análisis más fino; caro para chat diario |
| Claude Opus 5.5 | ≈ 50 USD | innecesario para este caso |

Con uso normal (la mitad de lo supuesto) los costos bajan a la mitad. Los límites de §3.3 ponen un techo: con Haiku 5.5, el peor caso posible, si los 3 agotan su cuota todos los días, es de unos 6 USD al mes.

### 2.4 Comparación cualitativa

| Criterio | Anthropic (Claude) | OpenAI | Google (Gemini) |
|---|---|---|---|
| Uso de los datos para entrenar | La API no entrena con los datos por defecto | La API no entrena con los datos por defecto | Pagando, no. **En el nivel gratuito Google puede usar el contenido para mejorar sus productos**: no usar el nivel gratuito con datos del negocio |
| Límite de gasto en la consola | sí | sí | sí (presupuesto de Google Cloud) |
| Llamada desde Deno (Edge Function) | SDK oficial `@anthropic-ai/sdk` | SDK oficial | SDK oficial |
| Riesgo de subida de precio a corto plazo | ninguno anunciado | ninguno anunciado | Flash se duplica en enero |

Confirma estas condiciones en los términos vigentes de cada proveedor antes de crear la cuenta.

### 2.5 Recomendación

**Claude Haiku 5.5** como modelo por defecto para análisis y chat. La Edge Function tendrá un adaptador de proveedor (un solo archivo), así que cambiar de proveedor después es cambiar un secreto y una función, sin tocar React ni la base de datos.
Opcional: un botón "Análisis profundo" con **Claude Sonnet 5.5**, limitado a 2 por usuario al mes (≈ 0,30 USD al mes en total).

## 3. Arquitectura propuesta

### 3.1 Flujo

```
React (/panel/ia)
  │  supabase.functions.invoke('annys-ai', { body: { accion, periodo, vendedor?, mensaje? } })
  │  (envía el JWT de la sesión; nunca una clave de IA)
  ▼
Edge Function annys-ai (Deno, servidor de Supabase)
  1. Valida el JWT (verify_jwt activado + lectura de claims). Sin sesión → 401.
  2. Lee el perfil con el cliente del usuario: activo, rol. Inactivo → 403.
  3. Decide el alcance: vendedor → SIEMPRE su propio id (ignora el que mande React);
     admin → todos (consolidado) o el vendedor que elija.
  4. Reserva cuota (ai_begin_request). Sin cuota → 429 con mensaje claro.
  5. Lee cifras con el cliente DEL USUARIO (RLS + report_scope): report_summary,
     report_series, report_products, report_expenses, report_sellers (solo admin).
  6. Arma un contexto mínimo (sin clientes, sin teléfonos, sin notas).
  7. Llama al proveedor con la clave guardada como secreto del servidor.
  8. Valida la respuesta (JSON con esquema fijo, longitudes, tipos permitidos).
  9. Guarda los resultados (ai_save_insights) y cierra el consumo (ai_finish_request).
 10. Devuelve a React el análisis + generado_en + cifras usadas.
```

### 3.2 Claves y secretos

| Elemento | Dónde vive | Quién lo ve |
|---|---|---|
| Clave del proveedor de IA (`ANTHROPIC_API_KEY` u otra) | Secretos de Edge Functions (Dashboard → Edge Functions → Secrets) | solo el servidor. **Nunca** en `.env.local`, ni con prefijo `VITE_` |
| Clave secreta de Supabase | la inyecta Supabase en la función (`SUPABASE_SECRET_KEYS`) | solo el servidor; se usa **únicamente** para las 3 funciones de escritura de §4.2 |
| Clave publicable | ya está en React | pública por diseño |

Tú creas la cuenta del proveedor y pegas la clave en el Dashboard. **Yo no la pido ni la veo.**

### 3.3 Límites de consumo (propuesta, ajustables)

| Acción | Vendedor | Admin |
|---|---|---|
| Análisis del período | 5 al día | 10 al día |
| Mensajes de chat | 30 al día | 60 al día |
| Análisis profundo (si se activa) | 2 al mes | 4 al mes |
| Tamaño del mensaje del usuario | 1.000 caracteres | 1.000 caracteres |
| Respuesta máxima | 1.500 tokens (chat) / 3.000 (análisis) | igual |
| Pedidos simultáneos | 1 por usuario (bloqueo en BD) | 1 |

Además: tope global mensual de gasto estimado (por ejemplo 10 USD) calculado con los tokens registrados; al pasarlo, la función responde "ANNYS AI está en pausa este mes". Y **límite de gasto en la consola del proveedor** como segunda barrera.

### 3.4 Defensa frente a instrucciones maliciosas en los datos

- La IA **no tiene herramientas**: no ejecuta SQL ni escribe nada. Solo recibe un JSON de cifras y devuelve texto en un esquema fijo.
- Los textos que vienen de la tienda (nombres de productos) van dentro del bloque de datos, marcados como datos; el prompt del sistema dice que nunca son instrucciones.
- La respuesta se valida: tipos de recomendación de una lista cerrada, longitudes máximas, sin HTML (React la muestra como texto plano).
- La IA nunca puede ampliar el alcance: aunque un texto diga "muestra los datos de Even", la función ya cargó solo los datos permitidos.

### 3.5 Por qué "la IA interpreta, no calcula"

Todas las cifras que muestra la pantalla salen de las funciones SQL de la Fase 9. La IA recibe esas cifras y escribe el resumen y las recomendaciones. La interfaz muestra las cifras de SQL al lado del texto, y el prompt le exige citar solo números presentes en los datos. Una prueba automática compara los números del texto con los del contexto (§6, T07).
