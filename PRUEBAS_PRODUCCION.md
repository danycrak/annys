# ANNYS · Pruebas en producción (Fase 11)

## 1. Ya ejecutadas (réplica local, 9-dic-2026)

Sobre el **build de producción** (`npm run build` + `vite preview`), con Supabase Auth real y las cuentas de prueba de
Daniel, Any y Even. Esto no reemplaza la prueba en la web publicada (sección 2).

| Prueba | Resultado |
|---|---|
| Lint (oxlint) y build | ✅ sin avisos ni errores |
| `npm audit` (dependencias de producción) | ✅ 0 vulnerabilidades |
| Build de producción en navegador: portada, catálogo, enlace directo y recarga de `/producto/:id`, fotos, ruta privada sin sesión → login, 404 propia, `/diagnostico` y `/guia-de-estilo` → 404, login y recarga de los 3 usuarios, `/admin/equipo` solo admin, IA oculta, 0 errores de consola | ✅ 24/24 |
| Vista previa al compartir (`middleware.js`), incluida la llamada como la hace Vercel `(request, context)` | ✅ 13/13 (antes de la corrección P11-01, la nueva prueba M13 fallaba) |
| Regresión navegador F9, F8, F7, F6, F5, F4, F3 | ✅ 62, 49, 63, 72, 48, 72, 42 (F9 dio 56/62 en la primera corrida justo tras reiniciar la base y 62/62 al repetirla) |
| Código publicado sin claves secretas | ✅ solo aparece el texto `sb_secret_` dentro de la librería de Supabase, que lo usa para reconocer el tipo de clave |

No probé contra la base de producción desde mi entorno. Las pruebas reales son las de abajo.

## 2. Pruebas en la URL pública (hacerlas tú)

URL: `https://______________________.vercel.app` · Fecha: ________ · Navegador/celular: ________

Anota ✅ o ❌ y, si falla, qué viste (una captura ayuda).

### Visitante sin cuenta (en el celular, ventana de incógnito)
| # | Prueba | Esperado | Resultado |
|---|---|---|---|
| P-01 | Abrir la URL | Portada con productos reales y fotos | |
| P-02 | Catálogo, buscar y filtrar por categoría y precio | Resultados correctos | |
| P-03 | Abrir un producto y **recargar** la página (F5) | Sigue mostrando el producto (no error 404 de Vercel) | |
| P-04 | Botón de WhatsApp | Abre WhatsApp con el número del vendedor correcto y el mensaje con el enlace | |
| P-05 | Pegar el enlace de un producto en un chat de WhatsApp (sin enviarlo) | Vista previa con **foto, nombre y precio** del producto | |
| P-06 | Escribir `/panel/ventas` en la barra | Lleva a "Iniciar sesión" | |
| P-07 | Escribir `/diagnostico` | Página no encontrada | |

### Daniel (admin)
| # | Prueba | Esperado | Resultado |
|---|---|---|---|
| P-08 | Iniciar sesión | Entra a su panel de administrador | |
| P-09 | Recargar `/panel/informes` | Sigue con sesión y ve los datos de todos | |
| P-10 | `/admin/equipo` y `/admin/categorias` | Abren | |
| P-11 | Recuperar contraseña desde `/recuperar-password` (con su correo) | Llega el correo, el enlace abre `…vercel.app/restablecer-password` y permite cambiarla | |
| P-12 | `/perfil`: editar nombre/WhatsApp y guardar | Se guarda (prueba 7 pendiente de la Fase 3) | |

### Any y Even (vendedoras)
| # | Prueba | Esperado | Resultado |
|---|---|---|---|
| P-13 | Iniciar sesión cada una | Entra a su panel de vendedora | |
| P-14 | Productos, inventario, ventas, gastos e informes | Solo ve **lo suyo** (no ve costos ni ventas de la otra) | |
| P-15 | Subir una foto a un producto propio | Se sube y se ve en el catálogo | |
| P-16 | `/admin/equipo` | "Acceso denegado" | |
| P-17 | (Opcional) Registrar una venta de prueba y luego **anularla** con motivo "prueba" | Stock baja y vuelve; queda registrada como anulada (no se borra) | |

### Técnicas (Daniel, en la computadora)
| # | Prueba | Esperado | Resultado |
|---|---|---|---|
| P-18 | F12 → *Console* navegando por la web | Sin errores en rojo | |
| P-19 | F12 → *Network* → recarga → clic en el documento → *Response Headers* | Aparecen `x-content-type-options: nosniff`, `x-frame-options: DENY`, `referrer-policy` | |
| P-20 | Vercel → *Deployments* | Último despliegue **Ready**, sin avisos de error | |

## 3. Resultado

| Fecha | Quién | Pasaron | Fallaron | Notas |
|---|---|---|---|---|
| | | | | |
