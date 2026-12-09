-- =============================================================================
-- ANNYS · Migración 11 · Vistas públicas del catálogo y vistas de apoyo
-- =============================================================================
-- El visitante sin cuenta NUNCA lee las tablas products / profiles. Lee estas vistas,
-- que exponen solo columnas públicas y solo productos activos de vendedores activos.
-- Son vistas "security definer" a propósito (se ejecutan con permisos del dueño):
-- así el público ve el catálogo sin poder pedir cost_price, stock exacto ni datos
-- privados de los vendedores. Supabase las marca con una advertencia en el
-- Security Advisor; está documentado como decisión intencional en ARQUITECTURA.md.

create view public.catalog_products
with (security_barrier = true)
as
select
  p.id,
  p.name,
  p.description,
  p.sale_price,
  (p.stock > 0)              as in_stock,
  p.featured,
  p.category_id,
  c.name                     as category_name,
  c.slug                     as category_slug,
  p.seller_id,
  s.full_name                as seller_name,
  s.whatsapp_number          as seller_whatsapp,
  (select i.storage_path
     from public.product_images i
    where i.product_id = p.id
    order by i.is_primary desc, i.sort_order, i.created_at
    limit 1)                 as primary_image_path,
  p.created_at
from public.products p
join public.categories c on c.id = p.category_id and c.active
join public.profiles   s on s.id = p.seller_id  and s.active
where p.active;

comment on view public.catalog_products is 'Catálogo público: productos activos sin costo ni stock exacto.';

create view public.catalog_product_images
with (security_barrier = true)
as
select i.id, i.product_id, i.storage_path, i.is_primary, i.sort_order
from public.product_images i
join public.catalog_products cp on cp.id = i.product_id;

comment on view public.catalog_product_images is 'Imágenes de los productos visibles en el catálogo público.';

create view public.catalog_sellers
with (security_barrier = true)
as
select s.id, s.full_name, s.whatsapp_number
from public.profiles s
where s.active
  and exists (select 1 from public.catalog_products cp where cp.seller_id = s.id);

comment on view public.catalog_sellers is 'Vendedores con productos publicados: solo nombre y WhatsApp.';

-- Productos con stock bajo. security_invoker: respeta RLS (cada vendedor ve los suyos).
create view public.low_stock_products
with (security_invoker = true)
as
select p.id, p.seller_id, p.name, p.stock, p.minimum_stock, p.active
from public.products p
where p.stock <= p.minimum_stock;

comment on view public.low_stock_products is 'Productos con stock en o por debajo del mínimo (respeta RLS).';

-- Supabase concede por defecto TODOS los permisos sobre objetos nuevos; en vistas
-- eso incluiría UPDATE/DELETE. Se retiran y se concede solo lectura.
revoke all on public.catalog_products, public.catalog_product_images,
              public.catalog_sellers, public.low_stock_products from anon, authenticated;

grant select on public.catalog_products, public.catalog_product_images, public.catalog_sellers to anon, authenticated;
grant select on public.low_stock_products to authenticated;
