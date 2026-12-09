# ANNYS · Pruebas Fase 12 (PWA)

## 1. Ejecutadas (réplica local, 9-dic-2026)

Build de producción (`npm run build` + `vite preview`) con Supabase Auth real, en Chrome con perfil normal (no
incógnito, porque en incógnito Chrome no instala apps). Script: `/tmp/f12/pwa.cjs`.

| # | Prueba | Resultado |
|---|---|---|
| W01 | Manifiesto: nombre, `start_url`, `display` standalone, colores | ✅ |
| W02 | Íconos 192/512 normales y maskable accesibles | ✅ |
| W03 | Accesos directos Catálogo, Mis productos, Nueva venta | ✅ |
| W04 | Service worker activo y controlando la página | ✅ |
| W05 | Chrome la considera instalable (`Page.getInstallabilityErrors` vacío) | ✅ |
| W06 | Caché de la app con `index.html` y los archivos de `/assets` | ✅ |
| W07 | Solo fotos públicas del catálogo en la caché de fotos | ✅ |
| W08 | **Ninguna** respuesta de la API de Supabase en caché tras recorrer productos, ventas, gastos, informes, cierres y perfil con Any | ✅ |
| W09 | Ninguna página privada guardada | ✅ |
| W10 | Precio cambiado en la base se ve al instante con el service worker activo | ✅ |
| W11 | Sin conexión: la app abre igual (no la página de error del navegador) | ✅ |
| W12 | Al perder internet aparece "Sin conexión" | ✅ |
| W13 | Al volver internet el aviso desaparece | ✅ |
| W14 | La sesión sigue intacta después | ✅ |
| W15 | Chrome ofrece instalar de verdad (`beforeinstallprompt`) y aparece "Instalar app" | ✅ |
| W16–W17 | El botón abre el aviso de instalación y luego se oculta | ✅ |
| W18 | "Instalar app" también en el menú del panel | ✅ |
| W19 | Versión nueva publicada → aviso "Hay una versión nueva · Actualizar" | ✅ |
| W20 | Al pulsar Actualizar: recarga con la versión nueva y borra la caché vieja | ✅ |
| W21 | Error de carga por versión vieja: recarga una vez, sin bucle | ✅ |
| W22 | Sin errores de consola | ✅ |
| W23 | iPhone (Safari simulado): "Instalar app" explica Compartir → Agregar a inicio | ✅ |

**Total: 23/23.**

| Regresión | Resultado |
|---|---|
| Lint y build | ✅ sin avisos |
| Build de producción (Fase 11) | ✅ 24/24 |
| Vista previa al compartir (middleware) | ✅ 13/13 |
| Navegador F9, F8, F7, F6, F5, F4, F3 | ✅ 62, 49, 63, 72, 48, 72, 42 |

Sin cambios en la base de datos, RLS, Storage ni variables de entorno.

## 2. En tu celular Android (después de `git push`)

URL: `https://______________________.vercel.app` · Teléfono: ________ · Fecha: ________

| # | Prueba | Esperado | Resultado |
|---|---|---|---|
| A-01 | Abrir la web en Chrome, bajar al pie | Botón **Instalar app** (puede tardar unos segundos la primera vez) | |
| A-02 | Pulsar Instalar app → Instalar | Ícono ANNYS en la pantalla de inicio, con el logo completo (sin recortes) | |
| A-03 | Abrir desde el ícono | Pantalla completa, sin barra de direcciones, barra superior rosada | |
| A-04 | Mantener pulsado el ícono | Accesos Catálogo, Mis productos, Nueva venta | |
| A-05 | Iniciar sesión, cerrar la app y volver a abrirla | Sigue con la sesión abierta | |
| A-06 | Modo avión con la app abierta | Aviso "Sin conexión" | |
| A-07 | Quitar modo avión | El aviso desaparece y todo funciona | |
| A-08 | Registrar una venta o editar un producto | Funciona igual que en la web | |
| A-09 | Subir una foto desde la cámara del teléfono | Se sube y se ve en el catálogo | |
| A-10 | (Tras otro `git push`) abrir la app | Aparece "Hay una versión nueva · Actualizar" y al pulsar se actualiza | |

Opcional en iPhone: Safari → Instalar app → seguir los pasos → abrir desde el ícono.
