import Button from './Button.jsx'
import Modal from './Modal.jsx'

/**
 * Confirmación antes de una acción importante.
 * peligro: usa el botón de color de error para acciones que no se pueden deshacer.
 */
export default function ConfirmDialog({
  abierto,
  titulo,
  children,
  textoConfirmar = 'Confirmar',
  textoCancelar = 'Cancelar',
  peligro = false,
  procesando = false,
  onConfirmar,
  onCancelar,
}) {
  return (
    <Modal
      abierto={abierto}
      onCerrar={procesando ? undefined : onCancelar}
      titulo={titulo}
      ancho="sm"
      pie={
        <>
          <Button variante="contorno" onClick={onCancelar} disabled={procesando}>
            {textoCancelar}
          </Button>
          <Button
            variante={peligro ? 'peligro' : 'primario'}
            onClick={onConfirmar}
            cargando={procesando}
          >
            {textoConfirmar}
          </Button>
        </>
      }
    >
      {children}
    </Modal>
  )
}
