-- =============================================================================
-- ANNYS · Fase 7 · P7-07 · Contactos públicos de vendedores más limitados
-- - Mismo nombre y mismas columnas (id, full_name, whatsapp_number) + columna nueva
--   "categories" (categorías que el vendedor ofrece en el catálogo).
-- - Solo vendedores ACTIVOS con al menos un producto PUBLICADO en el catálogo
--   (misma regla que la vista catalog_products). Quien no vende no aparece y su
--   WhatsApp no se entrega.
-- - No toca tablas, datos, RLS ni otros permisos. Idempotente.
-- Reversión: volver a la definición de 20261207100700_catalogo_publico.sql.
-- =============================================================================

create or replace view public.public_seller_contacts with (security_barrier = true) as
select
  s.id,
  s.full_name,
  s.whatsapp_number,
  coalesce(
    array(
      select distinct cp.category_name
      from public.catalog_products cp
      where cp.seller_id = s.id and cp.category_name is not null
      order by cp.category_name
    ),
    '{}'::text[]
  ) as categories
from public.profiles s
where s.active = true
  and s.role in ('seller', 'admin')
  and exists (select 1 from public.catalog_products cp where cp.seller_id = s.id);

comment on view public.public_seller_contacts is
  'Vendedores con productos publicados: nombre, WhatsApp y categorías que ofrecen. Sin correo ni datos privados.';

-- Mismos permisos que antes: solo lectura para el público y usuarios con sesión.
revoke all on public.public_seller_contacts from public, anon, authenticated;
grant select on public.public_seller_contacts to anon, authenticated;
