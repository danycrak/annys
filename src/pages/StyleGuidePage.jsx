import { useState } from 'react'
import { Inbox, MessageCircle, Receipt, ShoppingBag } from 'lucide-react'
import Alert from '@/components/ui/Alert.jsx'
import Badge from '@/components/ui/Badge.jsx'
import Button from '@/components/ui/Button.jsx'
import ConfirmDialog from '@/components/ui/ConfirmDialog.jsx'
import DataTable from '@/components/ui/DataTable.jsx'
import FormField from '@/components/ui/FormField.jsx'
import CategorySelect from '@/components/categories/CategorySelect.jsx'
import StatCard from '@/components/ui/StatCard.jsx'
import { EmptyState, ErrorState, LoadingState } from '@/components/ui/States.jsx'
import ProductCard from '@/components/catalog/ProductCard.jsx'
import { useToast } from '@/hooks/useToast.js'
import '@/components/ui/StatCard.css'
import './StyleGuidePage.css'

// Página interna para revisar visualmente la identidad de ANNYS (BRAND.md).
const COLORES = [
  { nombre: 'Rosa pastel', variable: '--color-rosa-pastel', hex: '#FCC0E4', uso: 'Color principal de marca' },
  { nombre: 'Rosa bolsa', variable: '--color-rosa-bolsa', hex: '#FBA3C0', uso: 'Decoración, íconos' },
  { nombre: 'Rosa destello', variable: '--color-rosa-destello', hex: '#F98DC8', uso: 'Acentos puntuales' },
  { nombre: 'Rosa profundo', variable: '--color-rosa-profundo', hex: '#B0306E', uso: 'Botón principal y enlaces' },
  { nombre: 'Rosa suave', variable: '--color-rosa-suave', hex: '#FDE7F3', uso: 'Fondos de sección' },
  { nombre: 'Negro', variable: '--color-negro', hex: '#111111', uso: 'Texto y botón secundario' },
  { nombre: 'Blanco', variable: '--color-blanco', hex: '#FFFFFF', uso: 'Superficies' },
  { nombre: 'WhatsApp', variable: '--color-whatsapp', hex: '#0E7A3E', uso: 'Botón de contacto' },
]

// Datos de EJEMPLO solo para esta guía interna (no son productos reales y no tienen WhatsApp).
const PRODUCTOS_EJEMPLO = [
  { id: 'ejemplo-1', nombre: 'Audífonos inalámbricos (ejemplo)', precio: 24.9, categoria: 'Tecnología', vendedor: 'Ejemplo', whatsapp: '', destacado: true },
  { id: 'ejemplo-2', nombre: 'Cartera de mano (ejemplo)', precio: 32, categoria: 'Bolsos y accesorios', vendedor: 'Ejemplo', whatsapp: '' },
  { id: 'ejemplo-3', nombre: 'Collar con dije (ejemplo)', precio: 15.5, categoria: 'Joyería', vendedor: 'Ejemplo', whatsapp: '' },
]

const FILAS_EJEMPLO = [
  { id: 1, nombre: 'Fila de ejemplo A', estado: 'Pagada', total: '$ 10,00' },
  { id: 2, nombre: 'Fila de ejemplo B', estado: 'Por cobrar', total: '$ 5,50' },
]

export default function StyleGuidePage() {
  const { avisar } = useToast()
  const [confirmar, setConfirmar] = useState(false)
  const [categoriaEjemplo, setCategoriaEjemplo] = useState('')

  return (
    <div className="contenedor seccion guia">
      <h1>Guía de estilo</h1>
      <Alert tipo="aviso" titulo="Página interna de referencia">
        Todo lo que ves aquí son datos de ejemplo, no productos ni cifras reales. Esta página no aparece en el menú de la
        tienda.
      </Alert>

      <section>
        <h2>Colores</h2>
        <ul className="guia__colores">
          {COLORES.map((c) => (
            <li key={c.variable} className="guia__color">
              <span className="guia__muestra" style={{ background: `var(${c.variable})` }} />
              <strong>{c.nombre}</strong>
              <code>{c.hex}</code>
              <small className="texto-tenue">{c.uso}</small>
            </li>
          ))}
        </ul>
      </section>

      <section>
        <h2>Tipografía</h2>
        <p className="guia__tipo guia__tipo--titulos">Poppins: títulos y precios</p>
        <p className="guia__tipo">Inter: textos, botones y formularios de toda la interfaz.</p>
        <p className="guia__tipo texto-acento guia__tipo--acento">Gracias por tu compra</p>
        <small className="texto-tenue">
          Great Vibes solo para frases decorativas cortas. El nombre ANNYS siempre es el logo.
        </small>
      </section>

      <section>
        <h2>Botones</h2>
        <div className="guia__botones">
          <Button icono={ShoppingBag}>Primario</Button>
          <Button variante="secundario">Secundario</Button>
          <Button variante="contorno">Contorno</Button>
          <Button variante="whatsapp" icono={MessageCircle}>
            WhatsApp
          </Button>
          <Button variante="fantasma">Fantasma</Button>
          <Button variante="peligro">Peligro</Button>
          <Button cargando>Guardando…</Button>
          <Button disabled>Deshabilitado</Button>
          <Button tamano="sm" variante="contorno">
            Pequeño
          </Button>
        </div>
        <p>
          Así se ve <a href="#enlace">un enlace</a> dentro de un texto.
        </p>
      </section>

      <section>
        <h2>Tarjetas de producto</h2>
        <div className="grilla-productos">
          {PRODUCTOS_EJEMPLO.map((p) => (
            <ProductCard key={p.nombre} producto={p} />
          ))}
        </div>
      </section>

      <section>
        <h2>Insignias y avisos</h2>
        <div className="guia__botones">
          <Badge tono="exito">Disponible</Badge>
          <Badge tono="aviso">Stock bajo</Badge>
          <Badge tono="error">Agotado</Badge>
          <Badge tono="info">Información</Badge>
          <Badge tono="marca">Destacado</Badge>
          <Badge>Neutro</Badge>
        </div>
        <div className="guia__pila">
          <Alert tipo="info">Mensaje informativo.</Alert>
          <Alert tipo="exito">Datos guardados.</Alert>
          <Alert tipo="aviso">Revisa este dato.</Alert>
          <Alert tipo="error">No se pudo guardar.</Alert>
        </div>
      </section>

      <section>
        <h2>Indicadores y tablas</h2>
        <div className="indicadores">
          <StatCard icono={Receipt} titulo="Indicador (ejemplo)" valor="$ 0,00" nota="Nota de apoyo" />
          <StatCard icono={Receipt} titulo="Cargando" />
        </div>
        <DataTable
          titulo="Tabla de ejemplo"
          filas={FILAS_EJEMPLO}
          columnas={[
            { clave: 'nombre', titulo: 'Nombre', principal: true },
            { clave: 'estado', titulo: 'Estado' },
            { clave: 'total', titulo: 'Total', alinear: 'derecha' },
          ]}
        />
        <p className="texto-tenue">En celulares, cada fila se convierte en una tarjeta.</p>
      </section>

      <section>
        <h2>Estados</h2>
        <div className="guia__pila">
          <LoadingState />
          <EmptyState icono={Inbox} titulo="Estado vacío" compacto>
            Explica por qué no hay contenido.
          </EmptyState>
          <ErrorState compacto onReintentar={() => avisar('Reintentando (ejemplo)', 'info')} />
        </div>
      </section>

      <section>
        <h2>Ventanas y avisos breves</h2>
        <div className="guia__botones">
          <Button variante="contorno" onClick={() => setConfirmar(true)}>
            Abrir confirmación
          </Button>
          <Button variante="contorno" onClick={() => avisar('Aviso de ejemplo', 'exito')}>
            Mostrar aviso breve
          </Button>
        </div>
        <ConfirmDialog
          abierto={confirmar}
          titulo="¿Confirmar acción de ejemplo?"
          textoConfirmar="Sí, continuar"
          peligro
          onCancelar={() => setConfirmar(false)}
          onConfirmar={() => {
            setConfirmar(false)
            avisar('Acción de ejemplo confirmada', 'exito')
          }}
        >
          Así se piden las confirmaciones antes de acciones importantes.
        </ConfirmDialog>
      </section>

      <section>
        <h2>Formularios</h2>
        <form className="guia__formulario" onSubmit={(e) => e.preventDefault()}>
          <FormField etiqueta="Nombre del producto" placeholder="Ej.: Cartera de cuero" />
          <FormField
            etiqueta="Precio de venta (USD)"
            type="number"
            min="0"
            step="0.01"
            ayuda="Este precio es público."
          />
          <FormField etiqueta="Existencias" type="number" defaultValue="-1" error="No puede ser negativo." />
          <FormField etiqueta="Descripción" as="textarea" />
          <CategorySelect valor={categoriaEjemplo} onCambiar={setCategoriaEjemplo} />
          <Button type="submit">Guardar</Button>
        </form>
      </section>
    </div>
  )
}
