const PRIORIDAD = {
  high: { texto: 'Prioridad alta', tono: 'error' },
  critical: { texto: 'Prioridad crítica', tono: 'error' },
  normal: { texto: 'Prioridad media', tono: 'aviso' },
  low: { texto: 'Prioridad baja', tono: 'neutro' },
}

/** Texto y tono de la insignia de prioridad de un análisis. */
export const prioridad = (p) => PRIORIDAD[p] ?? PRIORIDAD.normal
