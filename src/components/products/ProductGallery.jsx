import { useState } from 'react'
import { ArrowDown, ArrowUp, ImageOff, Star, Trash2 } from 'lucide-react'
import Badge from '@/components/ui/Badge.jsx'
import Button from '@/components/ui/Button.jsx'
import ConfirmDialog from '@/components/ui/ConfirmDialog.jsx'
import { EmptyState } from '@/components/ui/States.jsx'
import { useToast } from '@/hooks/useToast.js'
import { eliminarFoto, elegirPrincipal, mensajeErrorFoto, reordenarFotos } from '@/services/productImagesService.js'
import './ProductGallery.css'

/**
 * Fotos de un producto en el panel: elegir la principal, cambiar el orden y eliminar.
 * La principal va siempre primero (es la que se ve en el catálogo); el resto se ordena con las flechas.
 * fotos: ya ordenadas (productsService.ordenarFotos). onCambio(): recargar el producto.
 */
export default function ProductGallery({ productoId, nombre, fotos, onCambio }) {
  const { avisar } = useToast()
  const [ocupado, setOcupado] = useState(null)
  const [aBorrar, setABorrar] = useState(null)

  const ejecutar = async (clave, accion, exito) => {
    setOcupado(clave)
    try {
      await accion()
      avisar(exito, 'exito')
      onCambio?.()
    } catch (error) {
      console.error(error)
      avisar(mensajeErrorFoto(error), 'error')
    } finally {
      setOcupado(null)
    }
  }

  const mover = (indice, delta) => {
    const ids = fotos.map((f) => f.id)
    const destino = indice + delta
    ;[ids[indice], ids[destino]] = [ids[destino], ids[indice]]
    ejecutar(`mover-${fotos[indice].id}`, () => reordenarFotos(productoId, ids), 'Orden actualizado.')
  }

  const confirmarBorrado = async () => {
    const foto = aBorrar
    await ejecutar(
      `borrar-${foto.id}`,
      () => eliminarFoto(foto, fotos.filter((f) => f.id !== foto.id)),
      'Foto eliminada.',
    )
    setABorrar(null)
  }

  if (!fotos.length)
    return (
      <EmptyState icono={ImageOff} titulo="Este producto aún no tiene fotos">
        Sin foto se muestra un dibujo genérico en el catálogo. La primera foto que subas será la principal.
      </EmptyState>
    )

  return (
    <>
      <ul className="galeria-editor" aria-label="Fotos del producto">
        {fotos.map((f, i) => (
          <li key={f.id} className={`galeria-editor__foto ${f.is_primary ? 'galeria-editor__foto--principal' : ''}`}>
            <img src={f.url} alt={`${nombre}, foto ${i + 1}${f.is_primary ? ' (principal)' : ''}`} loading="lazy" />
            <div className="galeria-editor__pie">
              {f.is_primary ? (
                <Badge tono="marca">Principal</Badge>
              ) : (
                <Button
                  variante="fantasma"
                  tamano="sm"
                  icono={Star}
                  cargando={ocupado === `principal-${f.id}`}
                  disabled={Boolean(ocupado)}
                  onClick={() => ejecutar(`principal-${f.id}`, () => elegirPrincipal(f.id), 'Foto principal actualizada.')}
                >
                  Hacer principal
                </Button>
              )}
              <span className="galeria-editor__botones">
                {!f.is_primary && (
                  <>
                    <button
                      type="button"
                      className="boton-icono"
                      aria-label={`Mover foto ${i + 1} antes`}
                      disabled={Boolean(ocupado) || i <= 1}
                      onClick={() => mover(i, -1)}
                    >
                      <ArrowUp size={18} aria-hidden="true" />
                    </button>
                    <button
                      type="button"
                      className="boton-icono"
                      aria-label={`Mover foto ${i + 1} después`}
                      disabled={Boolean(ocupado) || i === fotos.length - 1}
                      onClick={() => mover(i, 1)}
                    >
                      <ArrowDown size={18} aria-hidden="true" />
                    </button>
                  </>
                )}
                <button
                  type="button"
                  className="boton-icono boton-icono--peligro"
                  aria-label={`Eliminar foto ${i + 1}`}
                  disabled={Boolean(ocupado)}
                  onClick={() => setABorrar(f)}
                >
                  <Trash2 size={18} aria-hidden="true" />
                </button>
              </span>
            </div>
          </li>
        ))}
      </ul>

      <ConfirmDialog
        abierto={Boolean(aBorrar)}
        titulo="¿Eliminar esta foto?"
        textoConfirmar="Eliminar foto"
        peligro
        procesando={Boolean(ocupado)}
        onConfirmar={confirmarBorrado}
        onCancelar={() => setABorrar(null)}
      >
        <p>
          La foto se quitará del producto y se borrará el archivo.
          {aBorrar?.is_primary && fotos.length > 1 ? ' La siguiente foto pasará a ser la principal.' : ''}
        </p>
      </ConfirmDialog>
    </>
  )
}
