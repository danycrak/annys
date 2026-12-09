/**
 * Interruptores de funciones opcionales.
 *
 * IA_ACTIVA: ANNYS AI (Fase 10). Apagada por decisión del 9-dic-2026: no aparece en el menú
 * y la ruta /panel/ia no existe. El código (pantalla, servicio, Edge Function y SQL) se conserva.
 * Para reactivarla: cambia a `true`, aplica supabase/auditoria/08_aplicar_fase10_ia.sql y sigue
 * DOCUMENTACION_PROVEEDOR_IA.md (cuenta de OpenAI, secretos y despliegue de la función annys-ai).
 */
export const IA_ACTIVA = false
