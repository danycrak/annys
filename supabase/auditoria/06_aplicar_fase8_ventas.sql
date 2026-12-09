-- =============================================================================
-- ANNYS · Fase 8 · Paquete para el SQL Editor de Supabase
-- Aplica la migración 20261208140000_ventas_pagos_devoluciones_fase8.sql:
--   historial de pagos (sale_payments), devoluciones parciales y anulaciones
--   (sale_returns, sale_return_items), vista sales_overview y funciones nuevas.
-- No borra datos ni reconstruye tablas. Quita UN permiso: editar amount_paid
-- directamente (ahora solo con register_payment). Se puede ejecutar más de una vez.
-- Las ventas que ya tenían pagos reciben un abono inicial para que el historial cuadre.
-- Uso: copia TODO este archivo en el SQL Editor y pulsa Run.
-- Resultado esperado al final: 8 filas con ok = true.
-- Después ejecuta supabase/tests/04_pruebas_fase8.sql (no deja datos).
-- =============================================================================
begin;
-- =====================================================================
-- Fase 8: historial de pagos, devoluciones parciales y anulaciones.
-- Solo agrega tablas y funciones. No borra datos ni reconstruye tablas.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Pagos (abonos y reembolsos)
-- ---------------------------------------------------------------------
create table if not exists public.sale_payments (
  id uuid primary key default gen_random_uuid(),
  sale_id uuid not null references public.sales(id) on delete restrict,
  seller_id uuid not null references public.profiles(id) on delete restrict,
  kind text not null default 'payment' check (kind in ('payment', 'refund')),
  amount numeric(12,2) not null check (amount > 0),
  paid_at timestamptz not null default now(),
  method text not null default 'cash' check (method in ('cash', 'transfer', 'card', 'other')),
  reference text check (reference is null or char_length(reference) <= 120),
  notes text check (notes is null or char_length(notes) <= 500),
  client_request_id uuid,
  created_by uuid references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  voided_at timestamptz,
  voided_by uuid references public.profiles(id) on delete restrict,
  void_reason text,
  constraint sale_payments_void_consistente check (
    (voided_at is null and voided_by is null and void_reason is null)
    or (voided_at is not null and voided_by is not null and char_length(trim(void_reason)) >= 3)
  )
);
create index if not exists sale_payments_sale_idx on public.sale_payments (sale_id);
create index if not exists sale_payments_seller_idx on public.sale_payments (seller_id);
create index if not exists sale_payments_paid_at_idx on public.sale_payments (paid_at);
create unique index if not exists sale_payments_request_key
  on public.sale_payments (sale_id, client_request_id) where client_request_id is not null;

comment on table public.sale_payments is
  'Historial de abonos (payment) y reembolsos (refund). sales.amount_paid = abonos - reembolsos no anulados. Solo se escribe por funciones.';

-- ---------------------------------------------------------------------
-- 2. Devoluciones y anulaciones
-- ---------------------------------------------------------------------
create table if not exists public.sale_returns (
  id uuid primary key default gen_random_uuid(),
  sale_id uuid not null references public.sales(id) on delete restrict,
  seller_id uuid not null references public.profiles(id) on delete restrict,
  kind text not null check (kind in ('return', 'cancellation')),
  reason text not null check (char_length(trim(reason)) between 3 and 500),
  returned_amount numeric(12,2) not null check (returned_amount >= 0),
  refund_amount numeric(12,2) not null default 0 check (refund_amount >= 0),
  client_request_id uuid,
  created_by uuid not null references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now()
);
create index if not exists sale_returns_sale_idx on public.sale_returns (sale_id);
create index if not exists sale_returns_seller_idx on public.sale_returns (seller_id);
create unique index if not exists sale_returns_request_key
  on public.sale_returns (sale_id, client_request_id) where client_request_id is not null;

create table if not exists public.sale_return_items (
  id uuid primary key default gen_random_uuid(),
  return_id uuid not null references public.sale_returns(id) on delete restrict,
  sale_item_id uuid not null references public.sale_items(id) on delete restrict,
  product_id uuid not null references public.products(id) on delete restrict,
  quantity integer not null check (quantity > 0),
  unit_price numeric(12,2) not null check (unit_price >= 0),
  line_total numeric(12,2) not null,
  constraint sale_return_items_total check (line_total = quantity * unit_price)
);
create index if not exists sale_return_items_return_idx on public.sale_return_items (return_id);
create index if not exists sale_return_items_item_idx on public.sale_return_items (sale_item_id);

comment on table public.sale_returns is
  'Devoluciones parciales/totales y anulaciones. Nunca se borran; el stock vuelve con movimientos return.';

-- ---------------------------------------------------------------------
-- 3. RLS y permisos: lectura del dueño y del admin; escritura solo por funciones
-- ---------------------------------------------------------------------
alter table public.sale_payments enable row level security;
alter table public.sale_returns enable row level security;
alter table public.sale_return_items enable row level security;

revoke all on public.sale_payments, public.sale_returns, public.sale_return_items from public, anon, authenticated;
grant select on public.sale_payments, public.sale_returns, public.sale_return_items to authenticated;

drop policy if exists sale_payments_owner_read on public.sale_payments;
create policy sale_payments_owner_read on public.sale_payments for select to authenticated
  using ((select public.is_active_user()) and (seller_id = (select auth.uid()) or (select public.is_admin())));

drop policy if exists sale_returns_owner_read on public.sale_returns;
create policy sale_returns_owner_read on public.sale_returns for select to authenticated
  using ((select public.is_active_user()) and (seller_id = (select auth.uid()) or (select public.is_admin())));

drop policy if exists sale_return_items_owner_read on public.sale_return_items;
create policy sale_return_items_owner_read on public.sale_return_items for select to authenticated
  using ((select public.is_active_user()) and exists (
    select 1 from public.sale_returns r
    where r.id = sale_return_items.return_id
      and (r.seller_id = (select auth.uid()) or (select public.is_admin()))));

-- El monto pagado ya no se edita directamente: solo con register_payment / void_payment.
revoke update (amount_paid) on public.sales from authenticated;

-- Auditoría de las tablas nuevas (mismo disparador que el resto).
drop trigger if exists sale_payments_audit on public.sale_payments;
create trigger sale_payments_audit after insert or update or delete on public.sale_payments
  for each row execute function public.audit_row_change();
drop trigger if exists sale_returns_audit on public.sale_returns;
create trigger sale_returns_audit after insert or update or delete on public.sale_returns
  for each row execute function public.audit_row_change();

-- ---------------------------------------------------------------------
-- 4. Estado de pago calculado sobre el total neto (total - devoluciones)
-- ---------------------------------------------------------------------
create or replace function public.sale_returned_amount(p_sale_id uuid)
returns numeric
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(returned_amount), 0)::numeric(12,2) from public.sale_returns where sale_id = p_sale_id;
$$;
revoke execute on function public.sale_returned_amount(uuid) from public, anon;
grant execute on function public.sale_returned_amount(uuid) to authenticated;

create or replace function public.guard_sales_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_net numeric(12,2);
begin
  if public.is_period_closed(old.seller_id, (old.sale_date at time zone 'America/Guayaquil')::date) then
    raise exception 'El mes de esta venta está cerrado; no se puede modificar' using errcode = '42501';
  end if;
  v_net := new.total - public.sale_returned_amount(new.id);
  if (new.sale_status = 'completed' or new.amount_paid is distinct from old.amount_paid)
     and new.amount_paid > v_net then
    raise exception 'El monto pagado (%) supera el total neto de la venta (%)', new.amount_paid, v_net;
  end if;
  new.payment_status := case when new.amount_paid >= v_net then 'paid'
                             when new.amount_paid > 0 then 'partial'
                             else 'pending' end;
  return new;
end;
$$;
revoke execute on function public.guard_sales_update() from public, anon, authenticated;

-- Recalcula sales.amount_paid desde el historial (uso interno de las funciones).
create or replace function public.recalc_sale_paid(p_sale_id uuid)
returns numeric
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_paid numeric(12,2);
begin
  select coalesce(sum(case kind when 'payment' then amount else -amount end), 0)
    into v_paid
  from public.sale_payments
  where sale_id = p_sale_id and voided_at is null;
  if v_paid < 0 then
    raise exception 'Los reembolsos no pueden superar lo cobrado';
  end if;
  update public.sales set amount_paid = v_paid where id = p_sale_id;
  return v_paid;
end;
$$;
revoke execute on function public.recalc_sale_paid(uuid) from public, anon, authenticated;

-- Método de pago: texto libre de ventas antiguas -> código.
create or replace function public.normalize_payment_method(p text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p is null then 'other'
    when lower(trim(p)) in ('cash', 'efectivo') then 'cash'
    when lower(trim(p)) in ('transfer', 'transferencia') then 'transfer'
    when lower(trim(p)) in ('card', 'tarjeta') then 'card'
    else 'other' end;
$$;

-- Ventas anteriores con pago: un abono inicial para que el historial cuadre.
insert into public.sale_payments (sale_id, seller_id, kind, amount, paid_at, method, notes)
select s.id, s.seller_id, 'payment', s.amount_paid, s.sale_date,
       public.normalize_payment_method(s.payment_method),
       'Registrado antes de la Fase 8'
         || case when s.payment_method is not null then ' (método: ' || s.payment_method || ')' else '' end
from public.sales s
where s.amount_paid > 0
  and not exists (select 1 from public.sale_payments p where p.sale_id = s.id);

-- Ventas anuladas o devueltas antes de la Fase 8 (con return_sale): se documentan
-- como devolución total sin mover stock otra vez (el stock ya volvió entonces).
with antiguas as (
  insert into public.sale_returns (sale_id, seller_id, kind, reason, returned_amount, refund_amount, created_by, created_at)
  select s.id, s.seller_id,
         case s.sale_status when 'cancelled' then 'cancellation' else 'return' end,
         'Registrada antes de la Fase 8', s.total, 0, s.seller_id, s.updated_at
  from public.sales s
  where s.sale_status in ('cancelled', 'returned')
    and not exists (select 1 from public.sale_returns r where r.sale_id = s.id)
  returning id, sale_id
)
insert into public.sale_return_items (return_id, sale_item_id, product_id, quantity, unit_price, line_total)
select a.id, si.id, si.product_id, si.quantity, si.unit_price, si.line_total
from antiguas a join public.sale_items si on si.sale_id = a.sale_id;
-- create_sale: igual que antes, y además registra el pago inicial en sale_payments.
CREATE OR REPLACE FUNCTION public.create_sale(p_client_request_id uuid, p_items jsonb, p_customer_name text DEFAULT NULL::text, p_customer_phone text DEFAULT NULL::text, p_sale_date timestamp with time zone DEFAULT now(), p_discount numeric DEFAULT 0, p_amount_paid numeric DEFAULT 0, p_payment_method text DEFAULT NULL::text, p_notes text DEFAULT NULL::text, p_seller_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid uuid := (select auth.uid());
  v_seller uuid := coalesce(p_seller_id, v_uid);
  v_existing public.sales;
  v_sale public.sales;
  v_item record;
  v_subtotal numeric(12,2) := 0;
  v_total numeric(12,2);
  v_discount numeric(12,2) := coalesce(p_discount, 0);
  v_paid numeric(12,2) := coalesce(p_amount_paid, 0);
  v_date timestamptz := coalesce(p_sale_date, now());
  v_count integer;
begin
  if v_uid is null or not public.is_active_user() then
    raise exception 'Debes iniciar sesión con un usuario activo' using errcode = '42501';
  end if;
  if v_seller <> v_uid and not public.is_admin() then
    raise exception 'Solo el administrador puede registrar ventas de otro vendedor' using errcode = '42501';
  end if;
  if not exists (select 1 from public.profiles where id = v_seller and active) then
    raise exception 'El vendedor no existe o está inactivo';
  end if;

  -- Idempotencia: el mismo pedido de la app no crea dos ventas.
  if p_client_request_id is not null then
    select * into v_existing from public.sales
    where seller_id = v_seller and client_request_id = p_client_request_id;
    if found then
      return jsonb_build_object('sale_id', v_existing.id, 'sale_number', v_existing.sale_number,
                                'total', v_existing.total, 'duplicated', true);
    end if;
  end if;

  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'La venta debe tener al menos un producto';
  end if;
  if v_date > now() + interval '1 day' then
    raise exception 'La fecha de la venta no puede ser futura';
  end if;
  if public.is_period_closed(v_seller, (v_date at time zone 'America/Guayaquil')::date) then
    raise exception 'El mes de esa fecha está cerrado; no se pueden registrar ventas' using errcode = '42501';
  end if;

  -- Normaliza los productos (agrupa repetidos) en una tabla temporal.
  if to_regclass('pg_temp.annys_sale_lines') is not null then
    drop table pg_temp.annys_sale_lines;
  end if;
  create temporary table annys_sale_lines (product_id uuid primary key, quantity integer not null) on commit drop;
  begin
    insert into pg_temp.annys_sale_lines (product_id, quantity)
    select (e ->> 'product_id')::uuid, sum((e ->> 'quantity')::integer)
    from jsonb_array_elements(p_items) e
    group by (e ->> 'product_id')::uuid;
  exception when others then
    raise exception 'Formato de productos no válido: cada línea necesita product_id (uuid) y quantity (entero)';
  end;
  if exists (select 1 from pg_temp.annys_sale_lines where product_id is null or quantity is null or quantity <= 0) then
    raise exception 'Cada producto necesita un product_id y una cantidad mayor que cero';
  end if;

  -- Bloquea los productos (en orden, para evitar bloqueos cruzados) y valida.
  perform 1 from public.products
  where id in (select product_id from pg_temp.annys_sale_lines)
  order by id
  for update;

  for v_item in
    select l.product_id, l.quantity, p.id as found_id, p.seller_id, p.active, p.stock, p.name, p.sale_price
    from pg_temp.annys_sale_lines l
    left join public.products p on p.id = l.product_id
    order by l.product_id
  loop
    if v_item.found_id is null then
      raise exception 'Producto no encontrado: %', v_item.product_id;
    end if;
    if v_item.seller_id <> v_seller then
      raise exception 'El producto "%" pertenece a otro vendedor', v_item.name using errcode = '42501';
    end if;
    if not v_item.active then
      raise exception 'El producto "%" está inactivo', v_item.name;
    end if;
    if v_item.quantity > v_item.stock then
      raise exception 'Stock insuficiente para "%": hay % y se piden %', v_item.name, v_item.stock, v_item.quantity;
    end if;
    v_subtotal := v_subtotal + v_item.quantity * v_item.sale_price;
  end loop;

  if coalesce(p_discount, 0) <> round(coalesce(p_discount, 0), 2) or coalesce(p_amount_paid, 0) <> round(coalesce(p_amount_paid, 0), 2) then
    raise exception 'Los importes admiten como máximo 2 decimales';
  end if;
  if v_discount < 0 or v_discount > v_subtotal then
    raise exception 'El descuento debe estar entre 0 y el subtotal (%)', v_subtotal;
  end if;
  v_total := v_subtotal - v_discount;
  if v_paid < 0 or v_paid > v_total then
    raise exception 'El monto pagado debe estar entre 0 y el total (%)', v_total;
  end if;

  begin
    insert into public.sales
      (seller_id, sale_date, customer_name, customer_phone, subtotal, discount, total, amount_paid,
       payment_status, payment_method, sale_status, notes, client_request_id)
    values
      (v_seller, v_date, nullif(trim(p_customer_name), ''), nullif(trim(p_customer_phone), ''),
       v_subtotal, v_discount, v_total, v_paid,
       case when v_paid >= v_total then 'paid' when v_paid > 0 then 'partial' else 'pending' end,
       case when v_paid > 0 then public.normalize_payment_method(p_payment_method) else nullif(trim(p_payment_method), '') end, 'completed', p_notes, p_client_request_id)
    returning * into v_sale;
  exception when unique_violation then
    -- Otro intento simultáneo con el mismo client_request_id ganó la carrera.
    select * into v_existing from public.sales
    where seller_id = v_seller and client_request_id = p_client_request_id;
    return jsonb_build_object('sale_id', v_existing.id, 'sale_number', v_existing.sale_number,
                              'total', v_existing.total, 'duplicated', true);
  end;

  -- Pago inicial: primer registro del historial de abonos.
  if v_paid > 0 then
    insert into public.sale_payments (sale_id, seller_id, kind, amount, paid_at, method, notes, created_by)
    values (v_sale.id, v_seller, 'payment', v_paid, v_date,
            public.normalize_payment_method(p_payment_method), 'Pago inicial', v_uid);
  end if;

  -- Detalle con precio y costo congelados.
  insert into public.sale_items (sale_id, product_id, product_name, quantity, unit_price, unit_cost, line_total)
  select v_sale.id, p.id, p.name, l.quantity, p.sale_price, p.cost_price, l.quantity * p.sale_price
  from pg_temp.annys_sale_lines l join public.products p on p.id = l.product_id;

  -- Movimientos de inventario (con el stock antes y después).
  insert into public.inventory_movements
    (product_id, seller_id, movement_type, quantity, previous_stock, new_stock, description, reference_id)
  select p.id, p.seller_id, 'sale', l.quantity, p.stock, p.stock - l.quantity,
         'Venta ' || v_sale.sale_number, v_sale.id
  from pg_temp.annys_sale_lines l join public.products p on p.id = l.product_id;

  update public.products p set stock = p.stock - l.quantity
  from pg_temp.annys_sale_lines l where p.id = l.product_id;

  get diagnostics v_count = row_count;

  return jsonb_build_object('sale_id', v_sale.id, 'sale_number', v_sale.sale_number,
                            'total', v_sale.total, 'items', v_count, 'duplicated', false);
end;
$function$;
-- ---------------------------------------------------------------------
-- 5. Registrar un abono
-- ---------------------------------------------------------------------
create or replace function public.register_payment(
  p_sale_id uuid,
  p_amount numeric,
  p_paid_at timestamptz default now(),
  p_method text default 'cash',
  p_reference text default null,
  p_notes text default null,
  p_client_request_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_sale public.sales;
  v_pay public.sale_payments;
  v_net numeric(12,2);
  v_balance numeric(12,2);
  v_date timestamptz := coalesce(p_paid_at, now());
  v_paid numeric(12,2);
begin
  if v_uid is null or not public.is_active_user() then
    raise exception 'Debes iniciar sesión con un usuario activo' using errcode = '42501';
  end if;

  select * into v_sale from public.sales where id = p_sale_id for update;
  if not found then
    raise exception 'La venta no existe';
  end if;
  if v_sale.seller_id <> v_uid and not public.is_admin() then
    raise exception 'No puedes registrar pagos en ventas de otro vendedor' using errcode = '42501';
  end if;

  if p_client_request_id is not null then
    select * into v_pay from public.sale_payments
    where sale_id = p_sale_id and client_request_id = p_client_request_id;
    if found then
      return jsonb_build_object('payment_id', v_pay.id, 'amount_paid', v_sale.amount_paid,
                                'payment_status', v_sale.payment_status, 'duplicated', true);
    end if;
  end if;

  if v_sale.sale_status <> 'completed' then
    raise exception 'No se pueden registrar pagos en una venta %', 
      case v_sale.sale_status when 'cancelled' then 'anulada' else 'devuelta' end;
  end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'El monto del pago debe ser mayor que cero';
  end if;
  if p_amount <> round(p_amount, 2) then
    raise exception 'Los importes admiten como máximo 2 decimales';
  end if;
  if p_method is null or p_method not in ('cash', 'transfer', 'card', 'other') then
    raise exception 'Método de pago no válido';
  end if;
  if v_date > now() + interval '1 day' then
    raise exception 'La fecha del pago no puede ser futura';
  end if;
  if (v_date at time zone 'America/Guayaquil')::date < (v_sale.sale_date at time zone 'America/Guayaquil')::date then
    raise exception 'La fecha del pago no puede ser anterior a la venta';
  end if;
  if public.is_period_closed(v_sale.seller_id, (v_date at time zone 'America/Guayaquil')::date) then
    raise exception 'El mes de esa fecha está cerrado' using errcode = '42501';
  end if;

  v_net := v_sale.total - public.sale_returned_amount(v_sale.id);
  v_balance := v_net - v_sale.amount_paid;
  if p_amount > v_balance then
    raise exception 'El pago (%) supera el saldo pendiente (%)', p_amount, v_balance;
  end if;

  begin
    insert into public.sale_payments
      (sale_id, seller_id, kind, amount, paid_at, method, reference, notes, client_request_id, created_by)
    values
      (v_sale.id, v_sale.seller_id, 'payment', p_amount, v_date, p_method,
       nullif(trim(p_reference), ''), nullif(trim(p_notes), ''), p_client_request_id, v_uid)
    returning * into v_pay;
  exception when unique_violation then
    select * into v_pay from public.sale_payments
    where sale_id = p_sale_id and client_request_id = p_client_request_id;
    return jsonb_build_object('payment_id', v_pay.id, 'duplicated', true);
  end;

  v_paid := public.recalc_sale_paid(v_sale.id);
  select * into v_sale from public.sales where id = p_sale_id;

  return jsonb_build_object('payment_id', v_pay.id, 'amount_paid', v_paid,
                            'balance', v_net - v_paid, 'payment_status', v_sale.payment_status,
                            'duplicated', false);
end;
$$;
revoke execute on function public.register_payment(uuid, numeric, timestamptz, text, text, text, uuid) from public, anon;
grant execute on function public.register_payment(uuid, numeric, timestamptz, text, text, text, uuid) to authenticated;

-- ---------------------------------------------------------------------
-- 6. Anular un abono mal registrado (no se borra; queda con motivo)
-- ---------------------------------------------------------------------
create or replace function public.void_payment(p_payment_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_pay public.sale_payments;
  v_sale public.sales;
  v_paid numeric(12,2);
begin
  if v_uid is null or not public.is_active_user() then
    raise exception 'Debes iniciar sesión con un usuario activo' using errcode = '42501';
  end if;
  if p_reason is null or char_length(trim(p_reason)) < 3 then
    raise exception 'Indica el motivo de la anulación del pago (mínimo 3 caracteres)';
  end if;

  select * into v_pay from public.sale_payments where id = p_payment_id;
  if not found then
    raise exception 'El pago no existe';
  end if;
  select * into v_sale from public.sales where id = v_pay.sale_id for update;
  if v_sale.seller_id <> v_uid and not public.is_admin() then
    raise exception 'No puedes modificar pagos de otro vendedor' using errcode = '42501';
  end if;
  -- Releer el pago con la venta ya bloqueada (evita anularlo dos veces a la vez).
  select * into v_pay from public.sale_payments where id = p_payment_id for update;
  if v_pay.voided_at is not null then
    raise exception 'Ese pago ya está anulado';
  end if;
  if v_sale.sale_status <> 'completed' then
    raise exception 'La venta ya no está vigente; sus pagos no se pueden anular';
  end if;
  if v_pay.kind <> 'payment' then
    raise exception 'Los reembolsos de devoluciones no se anulan';
  end if;
  if public.is_period_closed(v_sale.seller_id, (v_pay.paid_at at time zone 'America/Guayaquil')::date) then
    raise exception 'El mes de ese pago está cerrado' using errcode = '42501';
  end if;

  update public.sale_payments
  set voided_at = now(), voided_by = v_uid, void_reason = trim(p_reason)
  where id = p_payment_id;

  v_paid := public.recalc_sale_paid(v_sale.id);
  select * into v_sale from public.sales where id = v_sale.id;
  return jsonb_build_object('amount_paid', v_paid, 'payment_status', v_sale.payment_status);
end;
$$;
revoke execute on function public.void_payment(uuid, text) from public, anon;
grant execute on function public.void_payment(uuid, text) to authenticated;
-- ---------------------------------------------------------------------
-- 7. Devoluciones (parciales o totales) y anulaciones: lógica común
-- ---------------------------------------------------------------------
create or replace function public.process_sale_return(
  p_sale_id uuid,
  p_kind text,
  p_items jsonb,
  p_reason text,
  p_refund_method text default 'cash',
  p_client_request_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_sale public.sales;
  v_ret public.sale_returns;
  v_prev_returned numeric(12,2);
  v_gross numeric(12,2);
  v_amount numeric(12,2);
  v_net_after numeric(12,2);
  v_refund numeric(12,2);
  v_remaining integer;
  v_status text;
  v_bad record;
  v_label text := case p_kind when 'cancellation' then 'Anulación' else 'Devolución' end;
begin
  if v_uid is null or not public.is_active_user() then
    raise exception 'Debes iniciar sesión con un usuario activo' using errcode = '42501';
  end if;
  if p_kind not in ('return', 'cancellation') then
    raise exception 'Tipo de operación no válido';
  end if;
  if p_reason is null or char_length(trim(p_reason)) < 3 then
    raise exception 'Indica el motivo (mínimo 3 caracteres)';
  end if;
  if char_length(trim(p_reason)) > 500 then
    raise exception 'El motivo admite como máximo 500 caracteres';
  end if;
  if coalesce(p_refund_method, 'cash') not in ('cash', 'transfer', 'card', 'other') then
    raise exception 'Método de reembolso no válido';
  end if;

  select * into v_sale from public.sales where id = p_sale_id for update;
  if not found then
    raise exception 'La venta no existe';
  end if;
  if v_sale.seller_id <> v_uid and not public.is_admin() then
    raise exception 'No puedes modificar ventas de otro vendedor' using errcode = '42501';
  end if;

  if p_client_request_id is not null then
    select * into v_ret from public.sale_returns
    where sale_id = p_sale_id and client_request_id = p_client_request_id;
    if found then
      return jsonb_build_object('return_id', v_ret.id, 'returned_amount', v_ret.returned_amount,
                                'refund_amount', v_ret.refund_amount, 'sale_status', v_sale.sale_status,
                                'duplicated', true);
    end if;
  end if;

  if v_sale.sale_status <> 'completed' then
    raise exception 'La venta ya está %', case v_sale.sale_status when 'cancelled' then 'anulada' else 'devuelta' end;
  end if;
  if public.is_period_closed(v_sale.seller_id, (v_sale.sale_date at time zone 'America/Guayaquil')::date) then
    raise exception 'El mes de esta venta está cerrado' using errcode = '42501';
  end if;

  -- Lo que queda por devolver de cada línea.
  if to_regclass('pg_temp.annys_return_lines') is not null then
    drop table pg_temp.annys_return_lines;
  end if;
  create temporary table annys_return_lines (
    sale_item_id uuid primary key, quantity integer not null
  ) on commit drop;

  if p_kind = 'cancellation' then
    insert into pg_temp.annys_return_lines (sale_item_id, quantity)
    select si.id, si.quantity - coalesce((
      select sum(ri.quantity) from public.sale_return_items ri where ri.sale_item_id = si.id), 0)
    from public.sale_items si
    where si.sale_id = v_sale.id;
    delete from pg_temp.annys_return_lines where quantity <= 0;
  else
    if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
      raise exception 'Indica al menos un producto y la cantidad a devolver';
    end if;
    begin
      insert into pg_temp.annys_return_lines (sale_item_id, quantity)
      select (e ->> 'sale_item_id')::uuid, sum((e ->> 'quantity')::integer)
      from jsonb_array_elements(p_items) e
      group by (e ->> 'sale_item_id')::uuid;
    exception when others then
      raise exception 'Formato no válido: cada línea necesita sale_item_id (uuid) y quantity (entero)';
    end;
    if exists (select 1 from pg_temp.annys_return_lines where sale_item_id is null or quantity is null or quantity <= 0) then
      raise exception 'Cada línea necesita un producto de la venta y una cantidad mayor que cero';
    end if;
  end if;

  if not exists (select 1 from pg_temp.annys_return_lines) then
    raise exception 'No quedan unidades por devolver en esta venta';
  end if;

  -- Validar pertenencia y cantidades (impide devolver dos veces).
  for v_bad in
    select l.sale_item_id, l.quantity, si.id as found_id, si.sale_id, si.product_name,
           si.quantity - coalesce((select sum(ri.quantity) from public.sale_return_items ri
                                   where ri.sale_item_id = si.id), 0) as pendiente
    from pg_temp.annys_return_lines l
    left join public.sale_items si on si.id = l.sale_item_id
  loop
    if v_bad.found_id is null or v_bad.sale_id <> v_sale.id then
      raise exception 'El producto % no pertenece a esta venta', v_bad.sale_item_id;
    end if;
    if v_bad.quantity > v_bad.pendiente then
      raise exception 'Solo quedan % unidad(es) de "%" por devolver', v_bad.pendiente, v_bad.product_name;
    end if;
  end loop;

  -- Bloquear productos en orden.
  perform 1 from public.products
  where id in (select si.product_id from public.sale_items si
               join pg_temp.annys_return_lines l on l.sale_item_id = si.id)
  order by id
  for update;

  -- ¿Queda algo por devolver después de esta operación?
  select coalesce(sum(si.quantity
           - coalesce((select sum(ri.quantity) from public.sale_return_items ri where ri.sale_item_id = si.id), 0)
           - coalesce(l.quantity, 0)), 0)
    into v_remaining
  from public.sale_items si
  left join pg_temp.annys_return_lines l on l.sale_item_id = si.id
  where si.sale_id = v_sale.id;

  v_prev_returned := public.sale_returned_amount(v_sale.id);
  select coalesce(sum(l.quantity * si.unit_price), 0) into v_gross
  from pg_temp.annys_return_lines l join public.sale_items si on si.id = l.sale_item_id;

  if v_remaining = 0 then
    v_amount := v_sale.total - v_prev_returned;           -- cierra exacto, sin residuos de redondeo
  elsif v_sale.subtotal > 0 then
    v_amount := least(round(v_gross * v_sale.total / v_sale.subtotal, 2), v_sale.total - v_prev_returned);
  else
    v_amount := 0;
  end if;

  v_net_after := v_sale.total - v_prev_returned - v_amount;
  v_refund := greatest(v_sale.amount_paid - v_net_after, 0);

  insert into public.sale_returns
    (sale_id, seller_id, kind, reason, returned_amount, refund_amount, client_request_id, created_by)
  values
    (v_sale.id, v_sale.seller_id, p_kind, trim(p_reason), v_amount, v_refund, p_client_request_id, v_uid)
  returning * into v_ret;

  insert into public.sale_return_items (return_id, sale_item_id, product_id, quantity, unit_price, line_total)
  select v_ret.id, si.id, si.product_id, l.quantity, si.unit_price, l.quantity * si.unit_price
  from pg_temp.annys_return_lines l join public.sale_items si on si.id = l.sale_item_id;

  -- Movimientos compensatorios (uno por producto) y stock.
  insert into public.inventory_movements
    (product_id, seller_id, movement_type, quantity, previous_stock, new_stock, description, reference_id)
  select p.id, p.seller_id, 'return', t.qty, p.stock, p.stock + t.qty,
         v_label || ' de ' || v_sale.sale_number || ': ' || trim(p_reason), v_sale.id
  from (select si.product_id, sum(l.quantity) as qty
        from pg_temp.annys_return_lines l join public.sale_items si on si.id = l.sale_item_id
        group by si.product_id) t
  join public.products p on p.id = t.product_id;

  update public.products p set stock = p.stock + t.qty
  from (select si.product_id, sum(l.quantity) as qty
        from pg_temp.annys_return_lines l join public.sale_items si on si.id = l.sale_item_id
        group by si.product_id) t
  where p.id = t.product_id;

  -- Reembolso de lo cobrado de más.
  if v_refund > 0 then
    insert into public.sale_payments (sale_id, seller_id, kind, amount, paid_at, method, notes, created_by)
    values (v_sale.id, v_sale.seller_id, 'refund', v_refund, now(), coalesce(p_refund_method, 'cash'),
            'Reembolso por ' || lower(v_label) || ': ' || trim(p_reason), v_uid);
  end if;

  v_status := case when v_remaining > 0 then 'completed'
                   when p_kind = 'cancellation' then 'cancelled'
                   else 'returned' end;

  update public.sales
  set amount_paid = amount_paid - v_refund,
      sale_status = v_status
  where id = v_sale.id
  returning * into v_sale;

  return jsonb_build_object('return_id', v_ret.id, 'returned_amount', v_amount,
                            'refund_amount', v_refund, 'sale_status', v_sale.sale_status,
                            'amount_paid', v_sale.amount_paid, 'duplicated', false);
end;
$$;
revoke execute on function public.process_sale_return(uuid, text, jsonb, text, text, uuid) from public, anon, authenticated;

create or replace function public.return_sale_items(
  p_sale_id uuid,
  p_items jsonb,
  p_reason text,
  p_refund_method text default 'cash',
  p_client_request_id uuid default null
)
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select public.process_sale_return(p_sale_id, 'return', p_items, p_reason, p_refund_method, p_client_request_id);
$$;
revoke execute on function public.return_sale_items(uuid, jsonb, text, text, uuid) from public, anon;
grant execute on function public.return_sale_items(uuid, jsonb, text, text, uuid) to authenticated;

create or replace function public.cancel_sale(
  p_sale_id uuid,
  p_reason text,
  p_refund_method text default 'cash',
  p_client_request_id uuid default null
)
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select public.process_sale_return(p_sale_id, 'cancellation', null, p_reason, p_refund_method, p_client_request_id);
$$;
revoke execute on function public.cancel_sale(uuid, text, text, uuid) from public, anon;
grant execute on function public.cancel_sale(uuid, text, text, uuid) to authenticated;

-- Compatibilidad: return_sale (Fase 2) ahora usa la misma lógica y deja registro.
create or replace function public.return_sale(p_sale_id uuid, p_reason text default null, p_new_status text default 'returned')
returns public.sales
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_sale public.sales;
  v_items jsonb;
begin
  if p_new_status not in ('returned', 'cancelled') then
    raise exception 'Estado no válido: usa returned o cancelled';
  end if;
  if p_new_status = 'cancelled' then
    perform public.process_sale_return(p_sale_id, 'cancellation', null,
                                       coalesce(nullif(trim(p_reason), ''), 'Anulación'), 'cash', null);
  else
    select jsonb_agg(jsonb_build_object('sale_item_id', si.id, 'quantity',
             si.quantity - coalesce((select sum(ri.quantity) from public.sale_return_items ri
                                     where ri.sale_item_id = si.id), 0)))
      into v_items
    from public.sale_items si
    where si.sale_id = p_sale_id
      and si.quantity > coalesce((select sum(ri.quantity) from public.sale_return_items ri
                                  where ri.sale_item_id = si.id), 0);
    perform public.process_sale_return(p_sale_id, 'return', v_items,
                                       coalesce(nullif(trim(p_reason), ''), 'Devolución total'), 'cash', null);
  end if;
  select * into v_sale from public.sales where id = p_sale_id;
  return v_sale;
end;
$$;
revoke execute on function public.return_sale(uuid, text, text) from public, anon;
grant execute on function public.return_sale(uuid, text, text) to authenticated;
-- ---------------------------------------------------------------------
-- 8. Vista de consulta con saldo (respeta RLS: security_invoker)
-- ---------------------------------------------------------------------
create or replace view public.sales_overview
with (security_invoker = true) as
select
  s.id, s.sale_number, s.seller_id, pr.full_name as seller_name,
  s.sale_date, s.customer_name, s.customer_phone,
  s.subtotal, s.discount, s.total, s.amount_paid,
  s.payment_status, s.payment_method, s.sale_status, s.notes,
  s.created_at, s.updated_at,
  coalesce(i.units, 0)::integer as units,
  coalesce(i.lines, 0)::integer as items_count,
  coalesce(r.returned_units, 0)::integer as returned_units,
  coalesce(r.returned_amount, 0)::numeric(12,2) as returned_amount,
  (s.total - coalesce(r.returned_amount, 0))::numeric(12,2) as net_total,
  greatest(s.total - coalesce(r.returned_amount, 0) - s.amount_paid, 0)::numeric(12,2) as balance,
  (s.sale_status = 'completed' and coalesce(r.returned_units, 0) > 0) as has_partial_return
from public.sales s
left join public.profiles pr on pr.id = s.seller_id
left join lateral (
  select sum(si.quantity) as units, count(*) as lines
  from public.sale_items si where si.sale_id = s.id
) i on true
left join lateral (
  select sum(sr.returned_amount) as returned_amount,
         (select sum(ri.quantity) from public.sale_return_items ri
          join public.sale_returns r2 on r2.id = ri.return_id
          where r2.sale_id = s.id) as returned_units
  from public.sale_returns sr where sr.sale_id = s.id
) r on true;

revoke all on public.sales_overview from public, anon, authenticated;
grant select on public.sales_overview to authenticated;
comment on view public.sales_overview is
  'Ventas con total neto (total - devoluciones), saldo pendiente y unidades. security_invoker: aplica la RLS de sales.';
-- close_month: igual que antes, pero resta devoluciones parciales.
CREATE OR REPLACE FUNCTION public.close_month(p_year integer, p_month integer, p_seller_id uuid DEFAULT NULL::uuid)
 RETURNS monthly_closings
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid uuid := (select auth.uid());
  v_seller uuid := coalesce(p_seller_id, v_uid);
  v_start date;
  v_end date;
  v_today date := (now() at time zone 'America/Guayaquil')::date;
  v_row public.monthly_closings;
  v_sales numeric(12,2);
  v_cost numeric(12,2);
  v_expenses numeric(12,2);
  v_collected numeric(12,2);
  v_pending numeric(12,2);
  v_inventory numeric(12,2);
  v_snapshot jsonb;
begin
  if v_uid is null or not public.is_active_user() then
    raise exception 'Debes iniciar sesión con un usuario activo' using errcode = '42501';
  end if;
  if v_seller <> v_uid and not public.is_admin() then
    raise exception 'Solo el administrador puede cerrar el mes de otro vendedor' using errcode = '42501';
  end if;
  if not exists (select 1 from public.profiles where id = v_seller) then
    raise exception 'El vendedor no existe';
  end if;
  if p_month not between 1 and 12 or p_year not between 2020 and 2100 then
    raise exception 'Mes o año no válido';
  end if;

  v_start := make_date(p_year, p_month, 1);
  v_end := (v_start + interval '1 month' - interval '1 day')::date;
  if v_end >= v_today then
    raise exception 'Solo se pueden cerrar meses que ya terminaron (fin del periodo: %)', v_end;
  end if;
  if exists (select 1 from public.monthly_closings
             where seller_id = v_seller and period_start <= v_end and period_end >= v_start) then
    raise exception 'Ese mes ya está cerrado para este vendedor';
  end if;

  with s as (
    select * from public.sales
    where seller_id = v_seller and sale_status = 'completed'
      and (sale_date at time zone 'America/Guayaquil')::date between v_start and v_end
  )
  -- Fase 8: ventas netas de devoluciones parciales.
  select coalesce(sum(s.total - public.sale_returned_amount(s.id)), 0), coalesce(sum(s.amount_paid), 0),
         coalesce(sum(greatest(s.total - public.sale_returned_amount(s.id) - s.amount_paid, 0)), 0)
    into v_sales, v_collected, v_pending
  from s;

  select coalesce(sum((si.quantity - coalesce((select sum(ri.quantity) from public.sale_return_items ri
                                                where ri.sale_item_id = si.id), 0)) * si.unit_cost), 0) into v_cost
  from public.sale_items si
  join public.sales s on s.id = si.sale_id
  where s.seller_id = v_seller and s.sale_status = 'completed'
    and (s.sale_date at time zone 'America/Guayaquil')::date between v_start and v_end;

  select coalesce(sum(amount), 0) into v_expenses
  from public.expenses
  where seller_id = v_seller and expense_date between v_start and v_end;

  select coalesce(sum(stock * cost_price), 0) into v_inventory
  from public.products where seller_id = v_seller;

  v_snapshot := jsonb_build_object(
    'generated_at', now(),
    'timezone', 'America/Guayaquil',
    'sales_count', (select count(*) from public.sales
                    where seller_id = v_seller and sale_status = 'completed'
                      and (sale_date at time zone 'America/Guayaquil')::date between v_start and v_end),
    'cancelled_or_returned_count', (select count(*) from public.sales
                    where seller_id = v_seller and sale_status <> 'completed'
                      and (sale_date at time zone 'America/Guayaquil')::date between v_start and v_end),
    'units_sold', (select coalesce(sum(si.quantity - coalesce((select sum(ri.quantity) from public.sale_return_items ri
                                                              where ri.sale_item_id = si.id), 0)), 0) from public.sale_items si join public.sales s on s.id = si.sale_id
                    where s.seller_id = v_seller and s.sale_status = 'completed'
                      and (s.sale_date at time zone 'America/Guayaquil')::date between v_start and v_end),
    'total_discount', (select coalesce(sum(discount), 0) from public.sales
                    where seller_id = v_seller and sale_status = 'completed'
                      and (sale_date at time zone 'America/Guayaquil')::date between v_start and v_end),
    'top_products', coalesce((
      select jsonb_agg(t order by t.units desc, t.revenue desc) from (
        select si.product_id, max(si.product_name) as product_name,
               sum(si.quantity) as units, sum(si.line_total) as revenue
        from public.sale_items si join public.sales s on s.id = si.sale_id
        where s.seller_id = v_seller and s.sale_status = 'completed'
          and (s.sale_date at time zone 'America/Guayaquil')::date between v_start and v_end
        group by si.product_id
        order by sum(si.quantity) desc, sum(si.line_total) desc
        limit 5) t), '[]'::jsonb),
    'expenses_by_category', coalesce((
      select jsonb_object_agg(coalesce(expense_category, 'Sin categoría'), total) from (
        select expense_category, sum(amount) as total from public.expenses
        where seller_id = v_seller and expense_date between v_start and v_end
        group by expense_category) e), '{}'::jsonb),
    'products_low_stock', (select count(*) from public.products
                           where seller_id = v_seller and active and stock <= minimum_stock)
  );

  insert into public.monthly_closings
    (seller_id, period_start, period_end, total_sales, total_cost, gross_profit, total_expenses,
     net_profit, amount_collected, amount_pending, inventory_value, snapshot, closed_by)
  values
    (v_seller, v_start, v_end, v_sales, v_cost, v_sales - v_cost, v_expenses,
     v_sales - v_cost - v_expenses, v_collected, v_pending, v_inventory, v_snapshot, v_uid)
  returning * into v_row;

  return v_row;
end;
$function$;

commit;

-- Avisa a la API (PostgREST) para que vea las tablas, la vista y las funciones nuevas.
notify pgrst, 'reload schema';

-- Verificación (solo lectura)
select 'Existen las 3 tablas nuevas con RLS activa' as comprobacion,
       (select count(*) from pg_class where oid in (to_regclass('public.sale_payments'),
          to_regclass('public.sale_returns'), to_regclass('public.sale_return_items')) and relrowsecurity) = 3 as ok
union all
select 'La app solo puede leerlas; el público no',
       has_table_privilege('authenticated', 'public.sale_payments', 'select')
       and not has_table_privilege('authenticated', 'public.sale_payments', 'insert')
       and not has_table_privilege('anon', 'public.sale_payments', 'select')
       and not has_table_privilege('anon', 'public.sales_overview', 'select')
union all
select 'El monto pagado ya no se edita directamente',
       not has_column_privilege('authenticated', 'public.sales', 'amount_paid', 'update')
union all
select 'Funciones nuevas disponibles para usuarios con sesión',
       has_function_privilege('authenticated', 'public.register_payment(uuid, numeric, timestamptz, text, text, text, uuid)', 'execute')
       and has_function_privilege('authenticated', 'public.void_payment(uuid, text)', 'execute')
       and has_function_privilege('authenticated', 'public.return_sale_items(uuid, jsonb, text, text, uuid)', 'execute')
       and has_function_privilege('authenticated', 'public.cancel_sale(uuid, text, text, uuid)', 'execute')
       and not has_function_privilege('anon', 'public.cancel_sale(uuid, text, text, uuid)', 'execute')
union all
select 'Funciones internas cerradas a la app',
       not has_function_privilege('authenticated', 'public.process_sale_return(uuid, text, jsonb, text, text, uuid)', 'execute')
       and not has_function_privilege('authenticated', 'public.recalc_sale_paid(uuid)', 'execute')
union all
select 'La vista sales_overview respeta la RLS (security_invoker)',
       exists (select 1 from pg_class where oid = 'public.sales_overview'::regclass and 'security_invoker=true' = any(reloptions))
union all
select 'En todas las ventas: pagado = abonos − reembolsos',
       not exists (select 1 from public.sales s
                   where s.amount_paid <> coalesce((select sum(case p.kind when 'payment' then p.amount else -p.amount end)
                                                    from public.sale_payments p
                                                    where p.sale_id = s.id and p.voided_at is null), 0))
union all
select 'Ventas anuladas o devueltas antes de la Fase 8 quedaron documentadas',
       not exists (select 1 from public.sales s where s.sale_status <> 'completed'
                   and not exists (select 1 from public.sale_returns r where r.sale_id = s.id));
