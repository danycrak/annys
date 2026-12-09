# Pruebas de la Fase 10: ANNYS AI

## 1. Resultados en la réplica local (9-dic-2026)

Todas se ejecutaron con un **proveedor simulado**: un servidor local que imita la API Responses de OpenAI y devuelve respuestas normales, inventadas, maliciosas, vacías o errores. No se llamó a OpenAI ni se usó ninguna clave real.

| Prueba | Resultado |
|---|---|
| SQL `supabase/tests/06_pruebas_fase10.sql` | ✅ 35 de 35 |
| HTTP y navegador (`e2e10`) | ✅ 70 de 70 (dos corridas seguidas) |
| Paquete `08_aplicar_fase10_ia.sql` aplicado dos veces | ✅ 7 de 7 comprobaciones |
| Comprobación de tipos de la Edge Function (`deno check`) | ✅ |
| Regresión SQL F9, F8, F6, F5 | ✅ 47, 65, 52, 40 |
| Regresión SQL F2 | 81 de 83 (las 2 conocidas que dependen de datos previos) |
| Regresión navegador F9, F8, F7, F6, F5, F4, F3 | ✅ 62, 49, 63, 72, 48, 72, 42 |
| Lint y build | ✅ |

Nota: en la primera corrida de regresión, la prueba P03d de la Fase 4 (portada en el celular) falló una vez y pasó al repetirla sin cambios. Es una prueba sensible a los datos que dejan otras pruebas, no a esta fase.

## 2. Las 11 pruebas pedidas

| # | Prueba | Dónde | Resultado |
|---|---|---|---|
| 1 | Daniel ve el análisis consolidado | T01, T01b, T01c, U19–U21, B11, B12 | ✅ |
| 2 | Any solo ve sus datos | T02, T04b, T09a, U18, C01 | ✅ |
| 3 | Even solo ve sus datos | T03, S01d, C08 | ✅ |
| 4 | Un vendedor no puede pedir datos de otro manipulando la petición | T04, T04c, U18, B01, B02 | ✅ |
| 5 | Sin sesión o con cuenta inactiva no se usa la IA | T05a–c | ✅ |
| 6 | La clave de IA no está en el navegador | T06a, T06b, S04 | ✅ |
| 7 | La IA no inventa cifras (o se avisa) | T07a–c, U06 | ✅ |
| 8 | Límites de uso | T08a–g, B13–B15 | ✅ |
| 9 | Historial: guardar, leer, descartar, permisos | T09a–d, U13–U15, C01–C03 | ✅ |
| 10 | Sin datos y fallos del proveedor | T10a–d, U16, U17 | ✅ |
| 11 | Fecha y hora de generación | T11 | ✅ |

## 3. Seguridad adicional

| Prueba | Resultado |
|---|---|
| S01 Nadie inserta análisis falsos, llama funciones de servidor ni cambia límites desde la app | ✅ |
| S02 Respuesta maliciosa: HTML quitado, tipos normalizados, producto inventado descartado; los datos no son órdenes | ✅ |
| S03 No se envían clientes, teléfonos ni notas | ✅ |
| S05 `store: false` y modelo `gpt-6-luna` | ✅ |
| T08a 10 preguntas simultáneas con límite 3: nunca se supera | ✅ |
| V01–V03 Peticiones inválidas (acción, periodo > 366 días, pregunta > 1000 caracteres) | ✅ |
| U22 Celular a 390 px sin desplazamiento horizontal | ✅ |

## 4. Lo que haces tú en producción

Sigue `DOCUMENTACION_PROVEEDOR_IA.md`. Resumen:
1. **Requisito:** Fase 9 aplicada (`07_aplicar_fase9_reportes.sql` y `05_pruebas_fase9.sql` con 47 OK).
2. **Base de datos:** `supabase/auditoria/08_aplicar_fase10_ia.sql` → **7 filas `ok = true`**. Luego `supabase/tests/06_pruebas_fase10.sql` → **35 OK** (no deja datos ni llama a la IA).
3. **OpenAI:** cuenta, límite de gasto mensual y clave de proyecto.
4. **Supabase:** secretos `OPENAI_API_KEY` y `ANNYS_AI_ALLOWED_ORIGINS`; desplegar `annys-ai` desde el editor del Dashboard.
5. **Prueba con las 3 cuentas:**
   - [ ] Any: generar un análisis de un mes con ventas; las cifras coinciden con Informes; aparece la fecha de generación.
   - [ ] Any: hacer 2 preguntas en el chat.
   - [ ] Even: no ve nada de Any (ni en el análisis ni en el historial).
   - [ ] Daniel: "Todos los vendedores" y un vendedor concreto.
   - [ ] Historial: marcar leído y descartar.
   - [ ] OpenAI → Usage: consumo de céntimos.

**La prueba con el proveedor real todavía no se ha hecho**: solo se puede hacer con tu clave en tu proyecto.

## 5. Cómo repetir las pruebas locales

```bash
node /tmp/f10/mock.mjs &          # proveedor simulado en :9200 (modo en /tmp/f10/mock-mode)
node /tmp/f10/proxy10.mjs &       # Auth, REST, Storage y /functions/v1 en :8000
/tmp/f10/fn.sh &                  # Edge Function con Deno en :9100
bash /tmp/f8/correr.sh supabase/tests/06_pruebas_fase10.sql
node /tmp/f10/e2e10.cjs           # con Vite en :5173
```
