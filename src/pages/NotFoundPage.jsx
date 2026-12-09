import { MapPinOff } from 'lucide-react'
import Button from '@/components/ui/Button.jsx'
import { EmptyState } from '@/components/ui/States.jsx'
import { PATHS } from '@/routes/paths.js'

export default function NotFoundPage() {
  return (
    <section className="contenedor seccion">
      <h1 className="solo-lectores">Página no encontrada</h1>
      <EmptyState
        icono={MapPinOff}
        titulo="Página no encontrada"
        accion={
          <div style={{ display: 'flex', flexWrap: 'wrap', gap: 'var(--espacio-2)', justifyContent: 'center' }}>
            <Button to={PATHS.catalogo}>Ver el catálogo</Button>
            <Button to={PATHS.inicio} variante="contorno">
              Volver al inicio
            </Button>
          </div>
        }
      >
        La dirección que buscas no existe o cambió.
      </EmptyState>
    </section>
  )
}
