import { Users } from 'lucide-react'
import Alert from '@/components/ui/Alert.jsx'
import Badge from '@/components/ui/Badge.jsx'
import DataTable from '@/components/ui/DataTable.jsx'
import PageHeader from '@/components/ui/PageHeader.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import { useDatos } from '@/hooks/useDatos.js'
import { listTeam } from '@/services/panelService.js'
import { formatearFecha } from '@/utils/fechas.js'
import { formatearWhatsApp, normalizarWhatsApp } from '@/utils/whatsapp.js'

/** Solo admin (ruta protegida y RLS). */
export default function TeamPage() {
  const equipo = useDatos(listTeam, [])

  return (
    <section>
      <PageHeader titulo="Equipo" descripcion="Personas con acceso al panel de ANNYS." />

      <div style={{ marginBottom: 'var(--espacio-4)' }}>
        <Alert tipo="info">
          Vista de consulta. Activar vendedores y editar sus datos se hará desde una fase posterior. Un vendedor sin
          WhatsApp válido no recibe consultas desde el catálogo.
        </Alert>
      </div>

      {equipo.error ? (
        <ErrorState onReintentar={equipo.recargar} />
      ) : equipo.datos === undefined ? (
        <LoadingState texto="Cargando equipo…" />
      ) : (
        <DataTable
          titulo="Equipo"
          filas={equipo.datos}
          columnas={[
            { clave: 'full_name', titulo: 'Nombre', principal: true },
            {
              clave: 'role',
              titulo: 'Rol',
              render: (p) => <Badge tono={p.role === 'admin' ? 'marca' : 'neutro'}>{p.role === 'admin' ? 'Administrador' : 'Vendedor'}</Badge>,
            },
            { clave: 'email', titulo: 'Correo' },
            {
              clave: 'whatsapp_number',
              titulo: 'WhatsApp',
              render: (p) =>
                !p.whatsapp_number ? (
                  <Badge tono="aviso">Sin WhatsApp</Badge>
                ) : normalizarWhatsApp(p.whatsapp_number) ? (
                  formatearWhatsApp(p.whatsapp_number)
                ) : (
                  <Badge tono="error">Número no válido</Badge>
                ),
            },
            { clave: 'phone', titulo: 'Teléfono', ocultarEnMovil: true, render: (p) => p.phone || '—' },
            {
              clave: 'active',
              titulo: 'Estado',
              render: (p) => (p.active ? <Badge tono="exito">Activo</Badge> : <Badge tono="error">Inactivo</Badge>),
            },
            { clave: 'created_at', titulo: 'Desde', ocultarEnMovil: true, render: (p) => formatearFecha(p.created_at) },
          ]}
          vacio={<EmptyState icono={Users} titulo="No hay usuarios" />}
        />
      )}
    </section>
  )
}
