-- =============================================================================
-- ANNYS · Fase 6 · Paquete para el SQL Editor de Supabase
-- Pega TODO este archivo en Supabase → SQL Editor → Run.
-- Es la misma migración que supabase/migrations/20261208090000_productos_inventario_fase6.sql,
-- dentro de una transacción: si algo falla, no cambia nada.
-- No borra datos, no recrea tablas y no debilita políticas. Se puede correr dos veces.
-- Requisito: haber aplicado antes 03_aplicar_fase5_categorias.sql.
-- =============================================================================
begin;

-- P6-01 · El público ya no lee las tablas directamente (veía el stock exacto).
-- El catálogo sigue funcionando con las vistas catalog_products,
-- catalog_product_images y public_seller_contacts (sin costo ni stock exacto).
revoke select on public.products from anon;
revoke select on public.product_images from anon;

-- P6-02 · Usuario responsable de cada movimiento de inventario.
alter table public.inventory_movements
  add column if not exists created_by uuid references public.profiles (id) on delete restrict;
create index if not exists inventory_created_by_idx on public.inventory_movements (created_by);
comment on column public.inventory_movements.created_by is
  'Usuario que hizo el movimiento (sesión). Null en movimientos anteriores a la Fase 6.';

create or replace function public.set_movement_created_by()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.created_by := coalesce(new.created_by, (select auth.uid()));
  return new;
end;
$$;

revoke execute on function public.set_movement_created_by() from public, anon, authenticated;

drop trigger if exists inventory_movements_set_created_by on public.inventory_movements;
create trigger inventory_movements_set_created_by
  before insert on public.inventory_movements
  for each row execute function public.set_movement_created_by();

-- P6-03 · Cada foto debe estar en la carpeta de SU producto: {seller_id}/{product_id}/archivo
-- y un producto tiene como máximo 8 fotos.
create or replace function public.check_product_image()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_seller uuid;
  v_total integer;
begin
  select p.seller_id into v_seller from public.products p where p.id = new.product_id;
  if v_seller is null then
    raise exception 'El producto no existe.' using errcode = 'foreign_key_violation';
  end if;
  if split_part(new.storage_path, '/', 1) <> v_seller::text
     or split_part(new.storage_path, '/', 2) <> new.product_id::text
     or split_part(new.storage_path, '/', 3) = ''
     or split_part(new.storage_path, '/', 4) <> '' then
    raise exception 'La ruta de la foto no corresponde a este producto.'
      using errcode = 'check_violation', hint = 'ruta_foto';
  end if;
  if tg_op = 'INSERT' then
    select count(*) into v_total from public.product_images where product_id = new.product_id;
    if v_total >= 8 then
      raise exception 'Un producto admite como máximo 8 fotos.'
        using errcode = 'check_violation', hint = 'max_fotos';
    end if;
  end if;
  return new;
end;
$$;

revoke execute on function public.check_product_image() from public, anon, authenticated;

drop trigger if exists product_images_check on public.product_images;
create trigger product_images_check
  before insert or update of product_id, storage_path on public.product_images
  for each row execute function public.check_product_image();

-- P6-04 · Foto principal y orden en un solo paso. Se ejecutan con los permisos
-- de quien llama (RLS decide: dueño del producto o admin).
create or replace function public.set_primary_product_image(p_image_id uuid)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_product uuid;
begin
  select product_id into v_product from public.product_images where id = p_image_id;
  if v_product is null then
    raise exception 'La foto no existe o no tienes permiso.' using errcode = '42501';
  end if;
  update public.product_images set is_primary = false where product_id = v_product and is_primary and id <> p_image_id;
  update public.product_images set is_primary = true where id = p_image_id;
  if not found then
    raise exception 'No tienes permiso para cambiar esta foto.' using errcode = '42501';
  end if;
end;
$$;

create or replace function public.reorder_product_images(p_product_id uuid, p_image_ids uuid[])
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_total integer;
begin
  select count(*) into v_total from public.product_images where product_id = p_product_id;
  if v_total = 0 or v_total <> coalesce(array_length(p_image_ids, 1), 0)
     or exists (select 1 from unnest(p_image_ids) i
                where not exists (select 1 from public.product_images pi where pi.id = i and pi.product_id = p_product_id)) then
    raise exception 'La lista de fotos no coincide con las del producto.' using errcode = 'check_violation';
  end if;
  update public.product_images pi
     set sort_order = o.pos
    from unnest(p_image_ids) with ordinality as o(id, pos)
   where pi.id = o.id and pi.product_id = p_product_id;
end;
$$;

revoke execute on function public.set_primary_product_image(uuid) from public, anon;
grant execute on function public.set_primary_product_image(uuid) to authenticated;
revoke execute on function public.reorder_product_images(uuid, uuid[]) from public, anon;
grant execute on function public.reorder_product_images(uuid, uuid[]) to authenticated;

-- P6-05 · Las salidas y correcciones exigen motivo (entre 3 y 300 caracteres).
-- Misma firma y comportamiento que antes; solo se añade esa validación.
create or replace function public.adjust_inventory(
  p_product_id uuid,
  p_movement_type text,
  p_quantity integer,
  p_description text default null
)
returns public.inventory_movements
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_product public.products;
  v_new integer;
  v_qty integer;
  v_desc text := nullif(btrim(coalesce(p_description, '')), '');
  v_mov public.inventory_movements;
begin
  if v_uid is null or not public.is_active_user() then
    raise exception 'Debes iniciar sesión con un usuario activo' using errcode = '42501';
  end if;
  if p_movement_type not in ('entry', 'exit', 'adjustment') then
    raise exception 'Tipo de movimiento no válido: usa entry, exit o adjustment';
  end if;
  if p_quantity is null or p_quantity < 0 or (p_quantity = 0 and p_movement_type <> 'adjustment') then
    raise exception 'La cantidad debe ser mayor que cero';
  end if;

  select * into v_product from public.products where id = p_product_id for update;
  if not found then
    raise exception 'El producto no existe';
  end if;
  if v_product.seller_id <> v_uid and not public.is_admin() then
    raise exception 'No puedes mover el inventario de otro vendedor' using errcode = '42501';
  end if;

  if p_movement_type = 'entry' then
    v_new := v_product.stock + p_quantity;
    v_qty := p_quantity;
  elsif p_movement_type = 'exit' then
    if p_quantity > v_product.stock then
      raise exception 'Stock insuficiente: hay % y quieres sacar %', v_product.stock, p_quantity;
    end if;
    v_new := v_product.stock - p_quantity;
    v_qty := p_quantity;
  else
    v_new := p_quantity;
    v_qty := abs(v_new - v_product.stock);
    if v_qty = 0 then
      raise exception 'El conteo coincide con el stock actual; no hay nada que ajustar';
    end if;
  end if;

  if p_movement_type in ('exit', 'adjustment') and (v_desc is null or char_length(v_desc) < 3) then
    raise exception 'Indica el motivo de la salida o de la corrección' using errcode = 'check_violation';
  end if;
  if char_length(v_desc) > 300 then
    raise exception 'El motivo admite como máximo 300 caracteres' using errcode = 'check_violation';
  end if;

  update public.products set stock = v_new where id = v_product.id;

  insert into public.inventory_movements
    (product_id, seller_id, movement_type, quantity, previous_stock, new_stock, description, created_by)
  values
    (v_product.id, v_product.seller_id, p_movement_type, v_qty, v_product.stock, v_new, v_desc, v_uid)
  returning * into v_mov;

  return v_mov;
end;
$$;

revoke execute on function public.adjust_inventory(uuid, text, integer, text) from public, anon;
grant execute on function public.adjust_inventory(uuid, text, integer, text) to authenticated;

-- P6-06 · Nombre del producto: de 2 a 150 caracteres, sin espacios al inicio ni al final.
-- Descripción: hasta 2000. Se crean sin revisar lo existente; luego se validan si se puede.
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'products_name_format_check'
                   and conrelid = 'public.products'::regclass) then
    alter table public.products add constraint products_name_format_check
      check (name = btrim(name) and char_length(name) between 2 and 150) not valid;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'products_description_length_check'
                   and conrelid = 'public.products'::regclass) then
    alter table public.products add constraint products_description_length_check
      check (description is null or char_length(description) <= 2000) not valid;
  end if;
end;
$$;

do $$
begin
  begin
    alter table public.products validate constraint products_name_format_check;
  exception when check_violation then
    raise notice 'Hay productos con nombres fuera de formato; se aplicará al editarlos.';
  end;
  begin
    alter table public.products validate constraint products_description_length_check;
  exception when check_violation then
    raise notice 'Hay productos con descripciones de más de 2000 caracteres; se aplicará al editarlos.';
  end;
end;
$$;

commit;

-- Comprobación: deben salir 7 filas, todas con ok = true.
select 'El público ya no lee products' as elemento, not has_table_privilege('anon', 'public.products', 'SELECT') as ok
union all select 'El público ya no lee product_images', not has_table_privilege('anon', 'public.product_images', 'SELECT')
union all select 'Columna created_by en movimientos', exists (select 1 from information_schema.columns
  where table_schema = 'public' and table_name = 'inventory_movements' and column_name = 'created_by')
union all select 'Trigger de responsable', exists (select 1 from pg_trigger where tgname = 'inventory_movements_set_created_by')
union all select 'Trigger de rutas de fotos', exists (select 1 from pg_trigger where tgname = 'product_images_check')
union all select 'Funciones de fotos', exists (select 1 from pg_proc where proname = 'set_primary_product_image')
  and exists (select 1 from pg_proc where proname = 'reorder_product_images')
union all select 'Restricciones de nombre y descripción', (select count(*) = 2 from pg_constraint
  where conrelid = 'public.products'::regclass
    and conname in ('products_name_format_check', 'products_description_length_check'));
