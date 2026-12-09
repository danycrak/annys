-- =============================================================================
-- ANNYS · Fase 5 · Categorías dinámicas (P5-01, P5-02, P5-03)
-- Incremental e idempotente. No borra datos, no recrea tablas y no debilita
-- ninguna política existente. Si algún dato actual no cumple, falla sin cambiar nada.
-- =============================================================================

-- P5-01 · Formato de los datos de la categoría.
--   name: sin espacios al inicio, al final ni dobles; de 2 a 60 caracteres.
--         Junto con el índice único sobre lower(name), dos categorías no pueden
--         llamarse igual aunque cambien mayúsculas o espacios.
--   description: hasta 300 caracteres (o vacía = null).
--   icon: nombre de icono en minúsculas, números y guiones (o null).
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'categories_name_format_check'
                   and conrelid = 'public.categories'::regclass) then
    alter table public.categories add constraint categories_name_format_check check (
      name = btrim(name) and name !~ '\s{2,}' and char_length(name) between 2 and 60
    );
  end if;
  if not exists (select 1 from pg_constraint where conname = 'categories_description_length_check'
                   and conrelid = 'public.categories'::regclass) then
    alter table public.categories add constraint categories_description_length_check check (
      description is null or char_length(description) between 1 and 300
    );
  end if;
  if not exists (select 1 from pg_constraint where conname = 'categories_icon_format_check'
                   and conrelid = 'public.categories'::regclass) then
    alter table public.categories add constraint categories_icon_format_check check (
      icon is null or icon ~ '^[a-z0-9]+(-[a-z0-9]+)*$'
    );
  end if;
end;
$$;

-- P5-02 · Cada vendedora puede LEER las categorías (aunque estén inactivas) que usan
-- sus propios productos, para no perder el nombre en su panel. Solo lectura.
drop policy if exists categories_seller_read_own_used on public.categories;
create policy categories_seller_read_own_used on public.categories
  as permissive for select to authenticated
  using (exists (
    select 1 from public.products p
    where p.category_id = categories.id
      and p.seller_id = (select auth.uid())
  ));

-- P5-03 · Un producto no puede recibir una categoría inactiva (al crearlo o al
-- cambiarle la categoría). Los productos que ya la tenían no se modifican.
create or replace function public.check_product_category_active()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.category_id is not null
     and (tg_op = 'INSERT' or new.category_id is distinct from old.category_id)
     and not exists (select 1 from public.categories c where c.id = new.category_id and c.active) then
    raise exception 'La categoría elegida está inactiva o no existe.'
      using errcode = 'check_violation', hint = 'categoria_inactiva';
  end if;
  return new;
end;
$$;

revoke execute on function public.check_product_category_active() from public, anon, authenticated;

drop trigger if exists products_category_must_be_active on public.products;
create trigger products_category_must_be_active
  before insert or update of category_id on public.products
  for each row execute function public.check_product_category_active();
