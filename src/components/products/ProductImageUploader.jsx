import { useEffect, useId, useRef, useState } from 'react'
import { CircleAlert, CircleCheck, ImagePlus, LoaderCircle } from 'lucide-react'
import { useToast } from '@/hooks/useToast.js'
import { FOTOS, mensajeErrorFoto, subirFoto, validarFoto } from '@/services/productImagesService.js'
import './ProductGallery.css'

/**
 * Subir fotos de un producto (JPG, PNG o WebP, máx. 5 MB, máx. 8 por producto).
 * Se validan en el navegador (tipo real y tamaño), se optimizan a WebP y se suben a Storage.
 * La base y las políticas de Storage vuelven a comprobar permisos, ruta y límite.
 * producto: { id, sellerId }. fotos: las fotos actuales. onSubidas(): recargar el producto.
 */
export default function ProductImageUploader({ producto, fotos, onSubidas }) {
  const id = useId()
  const input = useRef(null)
  const { avisar } = useToast()
  const [cola, setCola] = useState([])
  const [arrastrando, setArrastrando] = useState(false)
  const subiendo = cola.some((c) => c.estado === 'subiendo' || c.estado === 'esperando')
  const libres = FOTOS.maxPorProducto - fotos.length

  // Libera las vistas previas al salir.
  const vistas = useRef([])
  useEffect(() => () => vistas.current.forEach((u) => URL.revokeObjectURL(u)), [])

  const procesar = async (archivos) => {
    if (subiendo || !archivos.length) return
    const lista = [...archivos]
    const entradas = lista.map((archivo, i) => {
      const vista = URL.createObjectURL(archivo)
      vistas.current.push(vista)
      return { clave: `${Date.now()}-${i}`, nombre: archivo.name, vista, estado: 'esperando', mensaje: null }
    })
    setCola(entradas)
    const actualizar = (clave, cambios) => setCola((c) => c.map((e) => (e.clave === clave ? { ...e, ...cambios } : e)))

    let hayPrincipal = fotos.some((f) => f.is_primary)
    let orden = fotos.reduce((m, f) => Math.max(m, f.sort_order), -1) + 1
    let ok = 0
    let espacio = libres
    for (const [i, archivo] of lista.entries()) {
      const { clave } = entradas[i]
      if (espacio <= 0) {
        actualizar(clave, { estado: 'error', mensaje: `Límite de ${FOTOS.maxPorProducto} fotos alcanzado.` })
        continue
      }
      const invalida = await validarFoto(archivo)
      if (invalida) {
        actualizar(clave, { estado: 'error', mensaje: invalida })
        continue
      }
      actualizar(clave, { estado: 'subiendo' })
      try {
        await subirFoto({ sellerId: producto.sellerId, productId: producto.id, archivo, esPrincipal: !hayPrincipal, orden })
        hayPrincipal = true
        orden += 1
        espacio -= 1
        ok += 1
        actualizar(clave, { estado: 'lista' })
      } catch (error) {
        console.error(error)
        actualizar(clave, { estado: 'error', mensaje: mensajeErrorFoto(error.causa ?? error) })
      }
    }
    if (ok) {
      avisar(ok === 1 ? 'Foto agregada.' : `${ok} fotos agregadas.`, 'exito')
      onSubidas?.()
    }
    if (input.current) input.current.value = ''
  }

  const soltar = (e) => {
    e.preventDefault()
    setArrastrando(false)
    procesar(e.dataTransfer.files)
  }

  return (
    <div className="subir-fotos">
      <div
        className={`subir-fotos__zona ${arrastrando ? 'subir-fotos__zona--activa' : ''} ${libres <= 0 ? 'subir-fotos__zona--llena' : ''}`}
        onDragOver={(e) => {
          e.preventDefault()
          if (libres > 0 && !subiendo) setArrastrando(true)
        }}
        onDragLeave={() => setArrastrando(false)}
        onDrop={libres > 0 && !subiendo ? soltar : (e) => e.preventDefault()}
      >
        <ImagePlus size={28} aria-hidden="true" />
        <label htmlFor={id} className="subir-fotos__boton boton boton--secundario">
          {subiendo ? 'Subiendo…' : 'Elegir fotos'}
        </label>
        <input
          ref={input}
          id={id}
          className="subir-fotos__input"
          type="file"
          accept={FOTOS.tipos.join(',')}
          multiple
          disabled={subiendo || libres <= 0}
          onChange={(e) => procesar(e.target.files)}
          aria-describedby={`${id}-ayuda`}
        />
        <small id={`${id}-ayuda`} className="texto-tenue">
          {libres <= 0
            ? `Ya tiene ${FOTOS.maxPorProducto} fotos (el máximo). Elimina una para agregar otra.`
            : `JPG, PNG o WebP de hasta 5 MB. Puedes agregar ${libres} ${libres === 1 ? 'foto más' : 'fotos más'}. También puedes arrastrarlas aquí.`}
        </small>
      </div>

      {cola.length > 0 && (
        <ul className="subir-fotos__cola" aria-live="polite" aria-label="Fotos en proceso">
          {cola.map((c) => (
            <li key={c.clave} className={`subir-fotos__item subir-fotos__item--${c.estado}`}>
              <img src={c.vista} alt="" className="subir-fotos__vista" />
              <span className="subir-fotos__nombre">{c.nombre}</span>
              <span className="subir-fotos__estado">
                {c.estado === 'subiendo' || c.estado === 'esperando' ? (
                  <>
                    <LoaderCircle size={16} className="boton__girando" aria-hidden="true" />
                    {c.estado === 'subiendo' ? 'Subiendo' : 'En espera'}
                  </>
                ) : c.estado === 'lista' ? (
                  <>
                    <CircleCheck size={16} aria-hidden="true" /> Lista
                  </>
                ) : (
                  <>
                    <CircleAlert size={16} aria-hidden="true" /> {c.mensaje}
                  </>
                )}
              </span>
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}
