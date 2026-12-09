# ANNYS · Diagnóstico Fase 12 · Aplicación instalable (PWA)

Fecha: 9-dic-2026 · Estado: **diagnóstico y propuesta, sin cambios**.

## 1. ¿Hace falta una app de Android?

**No por ahora.** ANNYS es una web adaptable al celular y tiene pocos usuarios internos (Daniel, Any y Even) y
clientes que solo miran el catálogo y escriben por WhatsApp. Una **PWA** (aplicación web instalable) da casi todo lo
que daría una app de tienda:

| | PWA (propuesta) | App en Google Play (Capacitor o TWA) |
|---|---|---|
| Ícono en la pantalla de inicio y pantalla completa sin barra del navegador | ✅ | ✅ |
| Se actualiza sola con cada `git push` | ✅ | Hay que volver a publicar en Play para cambios nativos |
| Funciona en Android, iPhone y computadora | ✅ | Solo Android (iPhone sería otra app) |
| Costo | 0 | Cuenta de Google Play (pago único de 25 USD), firma, revisión de Google, políticas de privacidad |
| Complejidad | Baja (≈ 6 archivos) | Media–alta: Android Studio, claves de firma, versiones |
| Aparece en Google Play | ❌ | ✅ |

Si más adelante quieren estar en Google Play, **la PWA se reutiliza**: se puede empaquetar como TWA (con
PWABuilder/Bubblewrap) o seguir con Capacitor, que es lo previsto en el stack. Nada de lo que hagamos ahora se pierde.

**Recomendación:** hacer la PWA en esta fase y dejar Google Play como opción futura.

## 2. Estado actual (revisado en el código)

| Punto | Estado |
|---|---|
| Manifiesto (`manifest.webmanifest`) | ❌ No existe. Sin él el celular no ofrece "Instalar app" |
| Service worker | ❌ No existe |
| Íconos | ✅ `icon-192.png`, `icon-512.png`, `apple-touch-icon.png` (180), `favicon-32.png`. ❌ Falta versión **maskable** (Android recorta el ícono en círculo o gota: el logo actual llena todo el cuadro y perdería el borde y el texto) |
| `theme-color` | ✅ `#FCC0E4` en `index.html` |
| HTTPS | ✅ Vercel |
| Sesión de Supabase | ✅ Se guarda en el almacenamiento del navegador; en la app instalada se mantiene igual |
| Datos privados | Se leen siempre en vivo de Supabase con RLS. **Deben seguir así** |
| Cabeceras en `vercel.json` | Falta que el service worker no quede en caché y que el manifiesto se sirva con su tipo correcto |

Criterios de Chrome para instalar: manifiesto con nombre, íconos 192/512, `start_url` y `display`; para mostrar
el aviso propio de instalación hace falta además un service worker con manejador `fetch`
([Chrome](https://developer.chrome.com/blog/update-install-criteria)).

## 3. Riesgos a evitar

| Riesgo | Cómo se evita |
|---|---|
| Mostrar datos viejos (stock, ventas, informes) | El service worker **nunca** guarda respuestas de la API de Supabase (`/rest`, `/auth`, `/functions`, `/storage` privado). Todo eso va siempre a la red |
| Guardar datos privados en el teléfono | Nada privado entra en la caché. Al cerrar sesión no queda información del panel |
| Quedarse con una versión vieja de la app | La página principal se pide primero a la red; si hay versión nueva, aparece "Hay una versión nueva · Actualizar" |
| Error "no se pudo cargar" tras un despliegue con la app abierta | Si falla la carga de una pantalla por versión vieja, la app se recarga una vez sola |
| Que el service worker rompa el desarrollo | Solo se registra en la web publicada, nunca con `npm run dev` |

## 4. Propuesta (P12-01 … P12-08)

| # | Cambio | Detalle |
|---|---|---|
| P12-01 | `public/manifest.webmanifest` | `name` "ANNYS – Tu bazar online", `short_name` "ANNYS", `lang` es, `start_url` `/`, `scope` `/`, `display` standalone, `theme_color` #FCC0E4, `background_color` #FFFFFF, íconos normales + maskable, accesos directos: **Catálogo**, **Mi panel**, **Nueva venta** |
| P12-02 | Íconos maskable 192/512 | Generados del logo actual sobre fondo blanco con margen de seguridad. No se cambia el logo |
| P12-03 | `public/sw.js` escrito a mano (sin librerías nuevas) | Archivos de la app (`/assets/*` con hash, íconos, fuentes): caché permanente. Páginas: red primero; sin conexión, la app abre y muestra "Sin conexión". Fotos **públicas** del catálogo (`/storage/v1/object/public/product-images/…`): caché con tope (≈150 fotos, 7 días) para que el catálogo cargue rápido. API de Supabase: **nunca** en caché |
| P12-04 | Registro y actualización | `src/pwa/registrarSW.js`: solo en producción; aviso "Hay una versión nueva · Actualizar" |
| P12-05 | Botón **Instalar app** | En el pie de la web y en el menú del panel. Android/computadora: abre el aviso de instalación. iPhone: muestra cómo hacerlo (Compartir → Agregar a inicio). Se oculta si ya está instalada |
| P12-06 | Aviso "Sin conexión" | Banner discreto cuando el teléfono pierde internet; los botones de guardar avisan en lugar de fallar en silencio |
| P12-07 | `index.html` y `vercel.json` | Enlace al manifiesto, metas para iPhone; `sw.js` sin caché y `manifest.webmanifest` con su tipo |
| P12-08 | Documentación y pruebas | `DOCUMENTACION_PWA.md`, `PRUEBAS_FASE_12.md`, `AVANCE.md`. Pruebas automáticas en la réplica (manifiesto válido, instalable, sin conexión, que **ninguna** respuesta de Supabase quede en caché, actualización de versión) + regresión F3–F9. Luego tú: instalarla en un Android real |

Sin cambios en la base de datos, RLS, Storage ni variables de entorno. No se agrega ninguna dependencia.

**Alternativa no recomendada:** `vite-plugin-pwa` (Workbox). Funciona con Vite 8, pero agrega dependencias y genera
reglas de caché más difíciles de auditar; para una app de este tamaño el service worker a mano (≈100 líneas) es más
claro y controlable.

## 5. Lo que necesito de ti

1. Aprobar la propuesta (o elegir la versión mínima: solo instalable, sin modo sin conexión ni caché de fotos).
2. La URL pública de Vercel, para las pruebas finales en el celular.
