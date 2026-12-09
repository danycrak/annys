# Contacto por WhatsApp · Fase 7

**Una consulta por WhatsApp no es una venta.** Abrir el chat no guarda nada en la base. Las ventas se registran a
mano desde el panel cuando se concretan (prueba W03: la tabla `sales` no cambia).

## De dónde sale el número

1. Cada producto pertenece a un vendedor (`products.seller_id`).
2. La vista `catalog_products` une el producto con el perfil de **su** vendedor y entrega `seller_whatsapp`.
3. El botón usa ese número. No hay números en el código, no se usa el correo y no se puede terminar en el
   WhatsApp de otro vendedor (prueba W06: las 10 tarjetas del catálogo apuntan a su propio vendedor).

## Formato del número (Ecuador)

WhatsApp necesita el formato internacional sin `+`: **`5939XXXXXXXX`** (12 dígitos).
`src/utils/whatsapp.js` → `normalizarWhatsApp()`:

| Guardado en el perfil | Enlace |
|---|---|
| `593991234567` | `wa.me/593991234567` |
| `0991234567` | `wa.me/593991234567` (se corrige) |
| `991234567` | `wa.me/593991234567` (se corrige) |
| Otro país, 11 a 15 dígitos sin 0 inicial | Se usa tal cual |
| Vacío o no válido (ej. `12345678`) | **No hay botón**: «Este vendedor aún no tiene WhatsApp registrado.» |

- En **Mi perfil** el número se valida y se guarda ya como `593…`. La pantalla muestra cómo lo verán los clientes
  («+593 99 123 4567»).
- En **Equipo** (admin) se marca «Sin WhatsApp» o «Número no válido».
- En el **panel del vendedor** se avisa si falta o no es válido.

Para revisar los números en producción (solo lectura), usa la consulta al final de `05_aplicar_fase7_catalogo.sql`.

## Mensaje automático

Se arma con datos reales y se codifica para la URL (`encodeURIComponent`):

```
Hola, vi este producto en ANNYS y quisiera más información:
Producto: Mochila urbana impermeable
Precio: $29,99
Enlace: https://<tu-dominio>/producto/<id>
¿Me puedes ayudar con más información?
```

Si el producto está agotado: «Hola, vi este producto en ANNYS y aparece agotado. ¿Volverá a estar disponible?» con
los mismos datos.

## Vendedores visibles

La vista `public_seller_contacts` (Fase 7) solo muestra a vendedores **activos con al menos un producto publicado**:
nombre, WhatsApp y categorías que ofrecen. Quien no vende no aparece y su número no se entrega. Nunca incluye correo,
teléfono personal, rol ni datos de autenticación.
