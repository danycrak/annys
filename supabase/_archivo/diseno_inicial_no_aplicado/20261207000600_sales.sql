-- =============================================================================
-- ANNYS · Migración 06 · Ventas y detalle de ventas
-- =============================================================================
-- Una conversación de WhatsApp NO es una venta. Las ventas se registran a mano,
-- con la función create_sale, cuando el vendedor confirma que se concretó.

create sequence public.sales_number_seq;

create table public.sales (
  id                 uuid primary key default gen_random_uuid(),
  seller_id          uuid not null references public.profiles (id) on delete restrict,
  sale_number        text not null unique
                       default ('V-' || lpad(nextval('public.sales_number_seq')::text, 6, '0')),
  client_request_id  uuid not null,
  customer_name      text check (customer_name is null or char_length(customer_name) <= 120),
  customer_phone     text check (customer_phone is null or customer_phone ~ '^\+?[0-9 ()-]{7,20}$'),
  sale_date          timestamptz not null default now(),
  subtotal           numeric(12, 2) not null check (subtotal >= 0),
  discount           numeric(12, 2) not null default 0 check (discount >= 0),
  total              numeric(12, 2) not null check (total >= 0),
  amount_paid        numeric(12, 2) not null default 0 check (amount_paid >= 0),
  payment_status     public.payment_status not null default 'pending',
  payment_method     text check (payment_method is null or payment_method in
                       ('cash', 'bank_transfer', 'card', 'deposit', 'other')),
  notes              text check (notes is null or char_length(notes) <= 1000),
  refunded_at        timestamptz,
  refund_reason      text,
  created_by         uuid references public.profiles (id) on delete set null default auth.uid(),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  constraint sales_total_math check (total = subtotal - discount),
  constraint sales_discount_le_subtotal check (discount <= subtotal),
  constraint sales_paid_le_total check (amount_paid <= total),
  constraint sales_refund_consistency check ((payment_status = 'refunded') = (refunded_at is not null)),
  -- Idempotencia: el mismo client_request_id no puede crear dos ventas.
  constraint sales_request_unique unique (seller_id, client_request_id)
);

comment on table public.sales is 'Ventas concretadas. Se crean con create_sale y se anulan con refund_sale; nunca se borran.';
comment on column public.sales.client_request_id is 'UUID generado por la app antes de enviar; evita duplicados si se reintenta la petición.';
comment on column public.sales.payment_status is 'Se calcula a partir de amount_paid (pending/partial/paid). refunded solo con refund_sale.';

create index sales_seller_date_idx on public.sales (seller_id, sale_date desc);
create index sales_status_idx on public.sales (seller_id, payment_status);

create trigger sales_set_updated_at
  before update on public.sales
  for each row execute function public.set_updated_at();

create table public.sale_items (
  id               uuid primary key default gen_random_uuid(),
  sale_id          uuid not null references public.sales (id) on delete restrict,
  product_id       uuid not null references public.products (id) on delete restrict,
  product_name     text not null,
  quantity         integer not null check (quantity > 0),
  unit_sale_price  numeric(12, 2) not null check (unit_sale_price >= 0),
  unit_cost_price  numeric(12, 2) not null check (unit_cost_price >= 0),
  subtotal         numeric(12, 2) generated always as (quantity * unit_sale_price) stored,
  total_cost       numeric(12, 2) generated always as (quantity * unit_cost_price) stored,
  constraint sale_items_product_once unique (sale_id, product_id)
);

comment on table public.sale_items is 'Detalle de cada venta con copia histórica del nombre, precio y costo del producto.';

create index sale_items_product_idx on public.sale_items (product_id);

-- -----------------------------------------------------------------------------
-- Reglas al editar una venta: solo datos del cliente, método, notas y monto pagado.
-- El estado de pago se deriva del monto pagado.
-- -----------------------------------------------------------------------------
create or replace function public.sales_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rpc boolean := coalesce(current_setting('annys.stock_rpc', true), '') = 'on';
begin
  if tg_op = 'UPDATE' and not v_rpc then
    if new.seller_id is distinct from old.seller_id
       or new.sale_number is distinct from old.sale_number
       or new.client_request_id is distinct from old.client_request_id
       or new.subtotal is distinct from old.subtotal
       or new.discount is distinct from old.discount
       or new.total is distinct from old.total
       or new.sale_date is distinct from old.sale_date
       or new.refunded_at is distinct from old.refunded_at
       or new.refund_reason is distinct from old.refund_reason
       or new.created_by is distinct from old.created_by then
      raise exception 'Solo se pueden editar los datos del cliente, el método de pago, las notas y el monto pagado'
        using errcode = '42501';
    end if;
    if old.payment_status = 'refunded' then
      raise exception 'Una venta devuelta ya no se puede modificar' using errcode = '42501';
    end if;
    if new.payment_status = 'refunded' then
      raise exception 'Para devolver una venta usa refund_sale' using errcode = '42501';
    end if;
  end if;

  if new.payment_status <> 'refunded' then
    new.payment_status := case
      when new.amount_paid >= new.total and new.total > 0 then 'paid'
      when new.total = 0 then 'paid'
      when new.amount_paid > 0 then 'partial'
      else 'pending'
    end::public.payment_status;
  end if;

  return new;
end;
$$;

create trigger sales_guard
  before insert or update on public.sales
  for each row execute function public.sales_guard();
