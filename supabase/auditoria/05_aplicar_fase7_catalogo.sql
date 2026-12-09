-- =============================================================================
-- ANNYS · Fase 7 · Paquete para el SQL Editor de Supabase
-- Aplica la migración 20261208120000_catalogo_publico_fase7.sql (P7-07).
-- No borra datos ni cambia tablas, RLS u otros permisos. Se puede ejecutar más de una vez.
-- Uso: copia TODO este archivo en el SQL Editor y pulsa Run.
-- Resultado esperado al final: 4 filas con ok = true.
-- =============================================================================
begin;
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
commit;

-- Avisa a la API (PostgREST) para que vea la columna nueva enseguida.
notify pgrst, 'reload schema';

-- Verificación (solo lectura)
select 'La vista tiene la columna categories' as comprobacion,
       exists (select 1 from information_schema.columns
               where table_schema = 'public' and table_name = 'public_seller_contacts'
                 and column_name = 'categories') as ok
union all
select 'El público solo puede leerla (sin insertar ni modificar)',
       has_table_privilege('anon', 'public.public_seller_contacts', 'select')
       and not has_table_privilege('anon', 'public.public_seller_contacts', 'insert')
       and not has_table_privilege('anon', 'public.public_seller_contacts', 'update')
union all
select 'No expone correo ni teléfono',
       not exists (select 1 from information_schema.columns
                   where table_schema = 'public' and table_name = 'public_seller_contacts'
                     and column_name in ('email', 'phone'))
union all
select 'Solo aparecen vendedores con productos publicados',
       not exists (select 1 from public.public_seller_contacts v
                   where not exists (select 1 from public.catalog_products cp where cp.seller_id = v.id));

-- Para revisar los números de WhatsApp (debe decir true en formato_ecuador_ok):
-- select full_name, whatsapp_number, whatsapp_number ~ '^5939[0-9]{8}$' as formato_ecuador_ok
-- from public.profiles where role in ('admin','seller') order by full_name;
