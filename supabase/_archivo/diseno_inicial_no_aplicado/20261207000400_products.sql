-- =============================================================================
-- ANNYS · Migración 04 · Productos e imágenes
-- =============================================================================

create table public.products (
  id             uuid primary key default gen_random_uuid(),
  seller_id      uuid not null references public.profiles (id) on delete restrict,
  category_id    uuid not null references public.categories (id) on delete restrict,
  name           text not null check (char_length(trim(name)) between 2 and 150),
  description    text check (description is null or char_length(description) <= 4000),
  cost_price     numeric(12, 2) not null default 0 check (cost_price >= 0),
  sale_price     numeric(12, 2) not null check (sale_price >= 0),
  stock          integer not null default 0 check (stock >= 0),
  minimum_stock  integer not null default 0 check (minimum_stock >= 0),
  active         boolean not null default true,
  featured       boolean not null default false,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

comment on table public.products is 'Productos. El público NO lee esta tabla: usa la vista catalog_products (sin costo ni stock).';
comment on column public.products.cost_price is 'Costo de adquisición. PRIVADO: solo el dueño y el administrador.';
comment on column public.products.stock is 'Solo cambia mediante funciones de inventario/ventas (queda registrado en inventory_movements).';

create index products_seller_idx on public.products (seller_id);
create index products_category_idx on public.products (category_id);
create index products_catalog_idx on public.products (active, featured, created_at desc);
create index products_low_stock_idx on public.products (seller_id) where stock <= minimum_stock;

create trigger products_set_updated_at
  before update on public.products
  for each row execute function public.set_updated_at();

-- -----------------------------------------------------------------------------
-- Reglas de negocio de productos (se ejecutan siempre, venga de donde venga la petición).
-- -----------------------------------------------------------------------------
create or replace function public.products_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_is_admin boolean := public.is_admin();
  v_uid uuid := auth.uid();
begin
  if tg_op = 'INSERT' then
    -- Un vendedor siempre crea productos a su nombre, aunque envíe otro seller_id.
    if v_uid is not null and not v_is_admin then
      new.seller_id := v_uid;
    elsif new.seller_id is null then
      new.seller_id := v_uid;
    end if;
  end if;

  if tg_op = 'UPDATE' then
    if new.seller_id is distinct from old.seller_id then
      raise exception 'No se puede cambiar el vendedor de un producto' using errcode = '42501';
    end if;
    -- El stock solo cambia por las funciones de inventario y ventas.
    if new.stock is distinct from old.stock
       and coalesce(current_setting('annys.stock_rpc', true), '') <> 'on' then
      raise exception 'El stock solo se modifica con adjust_inventory, create_sale o refund_sale'
        using errcode = '42501';
    end if;
  end if;

  if tg_op = 'INSERT'
     and not exists (select 1 from public.profiles where id = new.seller_id and active) then
    raise exception 'El vendedor del producto no existe o está inactivo';
  end if;

  if (tg_op = 'INSERT' or new.category_id is distinct from old.category_id)
     and not exists (select 1 from public.categories where id = new.category_id and active) then
    raise exception 'La categoría no existe o está inactiva';
  end if;

  return new;
end;
$$;

create trigger products_guard
  before insert or update on public.products
  for each row execute function public.products_guard();

-- -----------------------------------------------------------------------------
-- Imágenes de producto (los archivos viven en Storage, bucket product-images).
-- Ruta obligatoria: {seller_id}/{product_id}/{archivo}
-- -----------------------------------------------------------------------------
create table public.product_images (
  id            uuid primary key default gen_random_uuid(),
  product_id    uuid not null references public.products (id) on delete cascade,
  storage_path  text not null unique,
  is_primary    boolean not null default false,
  sort_order    integer not null default 0 check (sort_order >= 0),
  created_at    timestamptz not null default now()
);

comment on table public.product_images is 'Fotos de producto. storage_path apunta a un objeto del bucket product-images.';

create index product_images_product_idx on public.product_images (product_id, sort_order);
create unique index product_images_one_primary on public.product_images (product_id) where is_primary;

create or replace function public.product_images_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_seller uuid;
begin
  select seller_id into v_seller from public.products where id = new.product_id;
  if new.storage_path not like v_seller::text || '/' || new.product_id::text || '/%' then
    raise exception 'La ruta de la imagen debe ser {seller_id}/{product_id}/archivo';
  end if;
  return new;
end;
$$;

create trigger product_images_guard
  before insert or update on public.product_images
  for each row execute function public.product_images_guard();
