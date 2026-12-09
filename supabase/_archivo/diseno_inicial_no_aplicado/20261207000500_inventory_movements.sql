-- =============================================================================
-- ANNYS · Migración 05 · Movimientos de inventario (historial inmutable)
-- =============================================================================

create table public.inventory_movements (
  id              uuid primary key default gen_random_uuid(),
  product_id      uuid not null references public.products (id) on delete cascade,
  seller_id       uuid not null references public.profiles (id) on delete restrict,
  movement_type   public.movement_type not null,
  quantity        integer not null check (quantity <> 0),
  previous_stock  integer not null check (previous_stock >= 0),
  new_stock       integer not null check (new_stock >= 0),
  description     text check (description is null or char_length(description) <= 500),
  reference_id    uuid,
  created_by      uuid references public.profiles (id) on delete set null default auth.uid(),
  created_at      timestamptz not null default now(),
  constraint inventory_movements_math check (new_stock = previous_stock + quantity),
  constraint inventory_movements_sign check (
    (movement_type in ('in', 'return') and quantity > 0) or
    (movement_type in ('out', 'sale') and quantity < 0) or
    (movement_type = 'adjustment')
  )
);

comment on table public.inventory_movements is 'Historial de cada cambio de stock. quantity es con signo (+ entra, - sale). No se edita ni se borra.';
comment on column public.inventory_movements.reference_id is 'Id de la venta (sale/return) u otra operación relacionada.';

create index inventory_movements_product_idx on public.inventory_movements (product_id, created_at desc);
create index inventory_movements_seller_idx on public.inventory_movements (seller_id, created_at desc);
create index inventory_movements_reference_idx on public.inventory_movements (reference_id) where reference_id is not null;

-- Stock inicial de un producto nuevo: queda registrado como entrada.
create or replace function public.products_log_initial_stock()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.stock > 0 then
    insert into public.inventory_movements
      (product_id, seller_id, movement_type, quantity, previous_stock, new_stock, description)
    values
      (new.id, new.seller_id, 'in', new.stock, 0, new.stock, 'Stock inicial');
  end if;
  return new;
end;
$$;

create trigger products_initial_stock
  after insert on public.products
  for each row execute function public.products_log_initial_stock();
