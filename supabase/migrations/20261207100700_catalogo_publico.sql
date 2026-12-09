-- =============================================================================
-- ANNYS · Correcciones P08, P09 y P10 · Catálogo público y contactos
-- Las vistas se ejecutan con permisos del propietario (intencional): así muestran
-- solo columnas públicas a cualquiera, con o sin sesión, sin abrir las tablas.
-- =============================================================================

-- Productos publicados: activos, de vendedores activos y de categorías activas
-- (o sin categoría). Nunca expone cost_price ni el stock exacto.
create or replace view public.catalog_products with (security_barrier = true) as
select
  p.id,
  p.name,
  p.description,
  p.sale_price,
  p.featured,
  (p.stock > 0) as in_stock,
  p.category_id,
  c.name as category_name,
  p.seller_id,
  s.full_name as seller_name,
  s.whatsapp_number as seller_whatsapp,
  (select pi.storage_path from public.product_images pi
    where pi.product_id = p.id
    order by pi.is_primary desc, pi.sort_order, pi.created_at
    limit 1) as primary_image_path,
  p.created_at,
  p.updated_at
from public.products p
join public.profiles s on s.id = p.seller_id and s.active
left join public.categories c on c.id = p.category_id
where p.active
  and (p.category_id is null or c.active);

comment on view public.catalog_products is
  'Catálogo público: solo columnas públicas; in_stock en lugar del stock exacto.';

create or replace view public.catalog_product_images with (security_barrier = true) as
select pi.id, pi.product_id, pi.storage_path, pi.is_primary, pi.sort_order
from public.product_images pi
where exists (select 1 from public.catalog_products cp where cp.id = pi.product_id);

-- P10 · Mismo nombre y mismas columnas; ahora incluye al admin que también vende.
create or replace view public.public_seller_contacts with (security_barrier = true) as
select id, full_name, whatsapp_number
from public.profiles
where active = true and role in ('seller', 'admin');

revoke all on public.catalog_products, public.catalog_product_images, public.public_seller_contacts
  from public, anon, authenticated;
grant select on public.catalog_products, public.catalog_product_images, public.public_seller_contacts
  to anon, authenticated;
