# ANNYS AI (Fase 10)

> **Estado: apagada** (9-dic-2026). `src/config/funciones.js` → `IA_ACTIVA = false`. Para reactivarla, cámbialo a `true` y sigue `DOCUMENTACION_PROVEEDOR_IA.md`.

ANNYS AI resume las ventas, la utilidad y los gastos de un periodo y propone acciones concretas. También responde preguntas sobre el negocio.
**La IA no calcula nada**: interpreta las cifras que ya calculan en la base de datos las funciones de informes de la Fase 9.

## Dónde está

- Pantalla: **Panel → ANNYS AI** (`/panel/ia`). La ven Daniel, Any y Even.
- Edge Function: `supabase/functions/annys-ai/index.ts` (servidor de Supabase).
- Base de datos: migración `20261209090000_annys_ai_fase10.sql` (paquete `supabase/auditoria/08_aplicar_fase10_ia.sql`).
- Servicio de React: `src/services/aiService.js`. Componentes: `src/components/ai/`.

## Qué ve cada persona

| Usuario | Alcance |
|---|---|
| Daniel (admin) | Toda la tienda (consolidado, con comparativa de vendedores) o el vendedor que elija |
| Any, Even | Solo sus propios datos. Aunque cambien la dirección (`?vendedor=…`) o manipulen la petición, el servidor usa su propio id |

## La pantalla

| Bloque | De dónde sale |
|---|---|
| Filtro de periodo (y de vendedor para Daniel) | igual que Informes; máximo 366 días |
| Cuota del día | `ai_usage_today()` |
| Resumen | IA, con la fecha y hora de generación (hora de Ecuador) y el modelo |
| Cifras del periodo | SQL (`report_summary`), al lado del texto |
| Aviso de cifras no verificadas | el servidor compara cada número del texto con los datos enviados; si la IA menciona uno que no está, se avisa |
| Recomendaciones | IA, con prioridad (alta, media, baja), tipo y la cifra que la justifica |
| Productos destacados | IA elige entre los productos enviados; si nombra uno que no existe, se descarta |
| Alertas de inventario | **SQL**: productos activos bajo el mínimo y con 60 días o más sin vender. Usan el inventario actual y no gastan cuota |
| Chat | IA. La conversación **no se guarda**; se envían los 6 últimos mensajes como contexto |
| Historial | `ai_insights`: marcar como leído, descartar o recuperar, filtrar por tipo. Se oculta a los 90 días |

Si el periodo no tiene ventas, gastos ni productos, no se llama a la IA y no se gasta cuota.

## Flujo de un análisis

1. React llama a `annys-ai` con la sesión del usuario (`supabase.functions.invoke`). Nunca envía claves.
2. La función valida la sesión con Supabase Auth y lee el perfil (activo, rol).
3. Decide el alcance: vendedor → él mismo; admin → todos o el vendedor elegido.
4. Lee las cifras con los permisos del propio usuario: `report_summary` (periodo y periodo anterior), `report_products`, `report_expenses` y, para el consolidado, `report_sellers`.
5. Reserva cuota con `ai_begin_request` (límite diario, un pedido a la vez, tope mensual).
6. Llama a OpenAI (`gpt-6-luna`, API Responses, `store: false`) con un JSON de cifras y un esquema de respuesta fijo.
7. Valida la respuesta: quita HTML, normaliza prioridades y tipos, descarta productos inventados y marca las cifras no verificadas.
8. Registra el consumo (`ai_finish_request`) y guarda los resultados (`ai_save_insights`).

## Qué se envía a la IA

| Se envía | No se envía nunca |
|---|---|
| Totales del periodo y del periodo anterior, variaciones en % | nombre o teléfono de clientes |
| Hasta 30 productos (nombre, categoría, stock, mínimo, precio, costo, unidades, ingreso, utilidad, margen, días sin venta) con referencias P1, P2… | notas de ventas o de gastos |
| Gastos por categoría (totales) | ids internos, correos, claves |
| En el consolidado: nombre de pila de cada vendedor y sus totales | datos de otros vendedores a un vendedor |

## Límites (tabla `ai_settings`, ajustables por el admin)

| | Vendedor | Admin |
|---|---|---|
| Análisis por día | 5 | 10 |
| Preguntas por día | 30 | 60 |
| Tope de gasto estimado de toda la tienda al mes | 10 USD | |

Para cambiarlos (solo Daniel), en el SQL Editor:
```sql
update public.ai_settings set seller_chat_per_day = 40, monthly_budget_usd = 15 where id = 1;
-- Pausar ANNYS AI:
update public.ai_settings set enabled = false where id = 1;
```
El tope mensual usa el costo estimado con los tokens que informa OpenAI y los precios de la función (0,10 / 0,01 / 0,50 USD por millón). Pon también un límite de gasto en la cuenta de OpenAI como segunda barrera.

## Consumo

```sql
-- Consumo del mes por persona (SQL Editor)
select p.full_name, r.kind, count(*) as pedidos, sum(r.input_tokens) as entrada, sum(r.output_tokens) as salida,
       round(sum(r.estimated_cost_usd), 4) as usd
from public.ai_requests r join public.profiles p on p.id = r.user_id
where r.created_at >= date_trunc('month', now())
group by 1, 2 order by 1, 2;
```

## Errores que puede ver la persona

| Situación | Mensaje |
|---|---|
| Sin sesión o sesión vencida | Tu sesión expiró. Vuelve a iniciar sesión. |
| Cuota del día agotada | Llegaste al límite diario de ANNYS AI. Vuelve mañana. |
| Tope mensual | ANNYS AI alcanzó el tope de gasto de este mes. |
| IA pausada | ANNYS AI está desactivado por el administrador. |
| Falta la clave en Supabase | ANNYS AI todavía no está configurado. |
| Clave inválida | La clave del proveedor de IA no es válida. Avisa al administrador. |
| OpenAI caído o saturado | El servicio de IA no respondió / está saturado. Intenta de nuevo. |
| Función no desplegada | No se pudo contactar con ANNYS AI. |

## Cambiar de modelo o de proveedor

- Otro modelo de OpenAI: secreto `ANNYS_AI_MODEL` y, si cambia el precio, `ANNYS_AI_PRICE_INPUT`, `_CACHED` y `_OUTPUT`.
- Otro proveedor: se reemplaza solo la función `llamarModelo` de `index.ts`. React y la base de datos no cambian.
