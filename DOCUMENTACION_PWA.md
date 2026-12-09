# ANNYS · Aplicación instalable (PWA) · Fase 12

ANNYS se puede instalar como app en Android, iPhone y computadora desde el navegador. No pasa por Google Play ni
App Store, no cuesta nada y se actualiza sola con cada `git push`.

## 1. Cómo se instala

| Dispositivo | Pasos |
|---|---|
| Android (Chrome) | Abrir la web → botón **Instalar app** (pie de página o menú del panel) → *Instalar*. También: menú ⋮ → *Instalar app* |
| iPhone / iPad (Safari) | Botón **Instalar app** → muestra los pasos: *Compartir* → *Agregar a inicio* → *Agregar* |
| Computadora (Chrome / Edge) | Botón **Instalar app** o el ícono de instalar en la barra de direcciones |

Una vez instalada: ícono de ANNYS en la pantalla de inicio, se abre en pantalla completa y el botón "Instalar app" ya
no aparece. Al mantener pulsado el ícono en Android salen 3 accesos directos: **Catálogo**, **Mis productos** y
**Nueva venta** (los dos últimos piden iniciar sesión si no la hay).

## 2. Archivos

| Archivo | Qué hace |
|---|---|
| `public/manifest.webmanifest` | Nombre, colores, íconos, accesos directos. Es lo que permite instalarla |
| `public/icons/maskable-192.png`, `maskable-512.png` | Íconos para Android con margen de seguridad (el logo no se recorta) |
| `public/sw.js` | Service worker: qué se guarda en el teléfono y qué no (§3) |
| `vite.config.js` (plugin `annysServiceWorker`) | Al compilar, completa `sw.js` con la versión, la lista de archivos de la app y el origen de Supabase. Sin dependencias nuevas |
| `src/pwa/pwa.js`, `src/pwa/usePWA.js` | Registro del service worker (solo en la web publicada), aviso de versión nueva, instalación, estado de conexión |
| `src/components/pwa/AvisosPWA.jsx` | Avisos "Sin conexión" y "Hay una versión nueva · Actualizar" |
| `src/components/pwa/BotonInstalar.jsx` | Botón "Instalar app" (pie de la web y menú del panel) |
| `index.html` | Enlace al manifiesto y metas para iPhone |
| `vercel.json` | `sw.js` y el manifiesto sin caché del navegador y con su tipo correcto |

## 3. Qué se guarda en el teléfono (y qué no)

| Contenido | Regla |
|---|---|
| Archivos de la app (`index.html`, `/assets/*`, íconos, fuentes) | Se guardan al instalar. Cambian de nombre en cada versión, así que nunca quedan viejos |
| Páginas | Siempre se piden a internet primero. Solo sin conexión se abre la copia guardada de la app |
| Fotos **públicas** del catálogo | Copia rápida (máximo 150) que se actualiza sola en segundo plano |
| Productos, precios, stock, ventas, pagos, gastos, informes, cierres, perfiles, sesión (API de Supabase) | **Nunca** se guardan. Siempre en vivo, protegidos por RLS |
| Fotos o archivos privados de Storage, Edge Functions | **Nunca** se guardan |
| Cualquier envío (guardar, vender, subir fotos) | Nunca pasa por la caché |

Por eso, al cerrar sesión no queda información del panel en el teléfono, y un cambio de precio o stock se ve al
instante (prueba W10).

## 4. Sin conexión

- La app abre igual y muestra: *"Sin conexión. Lo que ves puede no estar actualizado y no se puede guardar nada hasta
  que vuelva internet."*
- Los datos no se muestran sin internet (no se guardan copias, a propósito). Al volver la conexión el aviso desaparece
  y todo sigue normal, sin perder la sesión.

## 5. Actualizaciones

1. Haces `git push` → Vercel publica la versión nueva.
2. Quien tenga la app abierta ve *"Hay una versión nueva de ANNYS · Actualizar"* (la app revisa al volver a ella y
   cada hora). Al pulsar, recarga con la versión nueva y borra la anterior.
3. Quien la abra de cero recibe la versión nueva directamente.
4. Si una pantalla no carga porque se publicó una versión nueva justo en ese momento, la app recarga sola una vez.

No hay que cambiar ningún número de versión a mano: se calcula de los archivos compilados.

## 6. Desarrollo

Con `npm run dev` el service worker **no** se registra (para que no guarde nada mientras programas). Para probar la
PWA en tu equipo:

```powershell
npm run build
npm run preview
```

y abre `http://localhost:4173`. Para borrar lo guardado en el navegador: F12 → *Application* → *Storage* →
*Clear site data*.

## 7. Google Play (futuro, opcional)

Esta misma PWA se puede publicar en Google Play sin rehacer nada:

- **TWA** con [PWABuilder](https://www.pwabuilder.com/) o Bubblewrap: empaqueta la web tal cual. Requiere cuenta de
  Google Play Console (pago único de 25 USD) y el archivo `/.well-known/assetlinks.json` en la web.
- **Capacitor** (previsto en el stack): si algún día se necesitan funciones nativas (cámara avanzada, notificaciones
  push en iPhone sin instalar, etc.).
