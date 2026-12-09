# Fotos de productos (Supabase Storage) · Fase 6

## Dónde se guardan

- Bucket **`product-images`**: lectura pública (las fotos de la tienda son públicas por naturaleza), límite
  de **5 MB** y tipos **JPG, PNG y WebP** configurados en el propio bucket.
- Ruta obligatoria: **`{seller_id}/{product_id}/{uuid}.{ext}`**. Ejemplo: `21e7…/9c1d…/3f2a….webp`.
- En la base (`product_images`) solo se guarda la **ruta**, nunca la imagen ni Base64.

## Quién puede hacer qué

| Acción | Dueña del producto | Admin | Otra vendedora | Público |
|---|---|---|---|---|
| Ver la foto (URL pública) | Sí | Sí | Sí | Sí |
| Subir / reemplazar / borrar archivo | Sí | Sí | **No** | **No** |
| Registrar, ordenar, elegir principal o quitar la foto | Sí | Sí | **No** | **No** |

Las políticas de Storage y las de `product_images` usan la misma función `can_manage_product_image(ruta)`:
comprueba que la carpeta `{seller_id}/{product_id}` corresponda a un producto del usuario (o que sea admin).
Desde la Fase 6 un trigger (`product_images_check`) además exige que la ruta registrada sea la del producto y
su dueño, sin subcarpetas extra, y limita a **8 fotos por producto**.

## Flujo en la app

1. Se elige o arrastra una o varias fotos.
2. El navegador valida tipo (por la firma real del archivo, no solo la extensión) y tamaño.
3. La foto se reduce a 1600 px como máximo y se convierte a **WebP** (más liviana). Si el navegador no puede,
   se sube la original ya validada.
4. Se sube a Storage y se registra en `product_images`. Si el registro falla, se borra el archivo (sin huérfanos).
5. La primera foto de un producto queda como **principal** (la del catálogo).

- **Elegir principal**: función `set_primary_product_image` (cambia la principal en un solo paso; nunca hay dos).
- **Reordenar**: flechas ↑ ↓; función `reorder_product_images` con la lista completa.
- **Eliminar**: con confirmación. Se quita el registro y luego el archivo; si era la principal, la siguiente pasa
  a serlo.

## Lo que nunca se hace

- No se usa la clave `service_role` en el navegador.
- No se vuelve público ningún archivo privado: el bucket solo contiene fotos de productos para la tienda.
- No se guardan imágenes en Base64 en PostgreSQL.
