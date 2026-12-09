/**
 * ANNYS · PWA (Fase 12): registro del service worker, aviso de versión nueva e instalación.
 * Estado pequeño fuera de React; los componentes lo leen con usePWA().
 * El service worker solo se registra en la web publicada (nunca con `npm run dev`).
 */
let estado = {
  hayVersionNueva: false,
  puedeInstalar: false, // Android / computadora con Chrome o Edge
  instalada: false,
  enLinea: typeof navigator === 'undefined' ? true : navigator.onLine,
}
const oyentes = new Set()
let eventoInstalar = null
let registro = null

const avisar = (cambios) => {
  estado = { ...estado, ...cambios } // objeto nuevo: React detecta el cambio
  oyentes.forEach((fn) => fn())
}

export const leerEstado = () => estado
export function suscribir(fn) {
  oyentes.add(fn)
  return () => oyentes.delete(fn)
}

export const esIOS = () =>
  /iphone|ipad|ipod/i.test(navigator.userAgent) ||
  (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1)

const enModoApp = () =>
  window.matchMedia?.('(display-mode: standalone)').matches || window.navigator.standalone === true

/** Abre el aviso del navegador para instalar. Devuelve true si la persona aceptó. */
export async function instalar() {
  if (!eventoInstalar) return false
  eventoInstalar.prompt()
  const { outcome } = await eventoInstalar.userChoice
  eventoInstalar = null
  avisar({ puedeInstalar: false })
  return outcome === 'accepted'
}

/** Activa la versión nueva: el service worker toma el control y la página se recarga. */
export function actualizar() {
  const esperando = registro?.waiting
  if (!esperando) return window.location.reload()
  esperando.postMessage({ tipo: 'ACTIVAR' })
}

function vigilar(reg) {
  registro = reg
  const revisar = (sw) => {
    if (!sw) return
    const alCambiar = () => {
      // "installed" con un controlador previo = hay una versión anterior abierta → ofrecer actualizar.
      if (sw.state === 'installed' && navigator.serviceWorker.controller) avisar({ hayVersionNueva: true })
    }
    alCambiar()
    sw.addEventListener('statechange', alCambiar)
  }
  revisar(reg.waiting)
  reg.addEventListener('updatefound', () => revisar(reg.installing))
  // Busca versiones nuevas al volver a la app y cada hora si queda abierta.
  document.addEventListener('visibilitychange', () => document.visibilityState === 'visible' && reg.update().catch(() => {}))
  setInterval(() => reg.update().catch(() => {}), 60 * 60 * 1000)
}

export function iniciarPWA() {
  avisar({ instalada: enModoApp() })
  window.addEventListener('online', () => avisar({ enLinea: true }))
  window.addEventListener('offline', () => avisar({ enLinea: false }))

  window.addEventListener('beforeinstallprompt', (e) => {
    e.preventDefault() // se muestra con nuestro botón "Instalar app"
    eventoInstalar = e
    avisar({ puedeInstalar: true })
  })
  window.addEventListener('appinstalled', () => {
    eventoInstalar = null
    avisar({ puedeInstalar: false, instalada: true })
  })

  // Si falla la carga de una pantalla porque se publicó una versión nueva con la app abierta,
  // recarga una sola vez (y nunca sin conexión, para no entrar en bucle).
  window.addEventListener('vite:preloadError', (e) => {
    const ultima = Number(sessionStorage.getItem('annys-recarga') ?? 0)
    if (!navigator.onLine || Date.now() - ultima < 10_000) return
    e.preventDefault()
    sessionStorage.setItem('annys-recarga', String(Date.now()))
    window.location.reload()
  })

  if (!import.meta.env.PROD || !('serviceWorker' in navigator)) return
  let recargando = false
  navigator.serviceWorker.addEventListener('controllerchange', () => {
    if (recargando || !estado.hayVersionNueva) return
    recargando = true
    window.location.reload()
  })
  window.addEventListener('load', () => {
    navigator.serviceWorker
      .register('/sw.js', { scope: '/' })
      .then(vigilar)
      .catch(() => {}) // sin service worker la web funciona igual
  })
}
