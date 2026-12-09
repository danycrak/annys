import Badge from '@/components/ui/Badge.jsx'

/** Estado de un cierre: vigente, rectificación o sustituido. */
export default function EstadoCierre({ c }) {
  if (c.superseded_by) return <Badge tono="neutro">Sustituido</Badge>
  if (c.closing_kind === 'rectification') return <Badge tono="info">Rectificación</Badge>
  return <Badge tono="exito">Vigente</Badge>
}
