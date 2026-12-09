-- =============================================================================
-- ANNYS · Fase 9 · Paquete para el SQL Editor de Supabase
-- Aplica la migración 20261208160000_reportes_cierres_fase9.sql:
--   · cobrar saldos de ventas de meses cerrados (sin alterar el cierre),
--   · cierre mensual v2 (cobrado por fecha de pago, inventario a fin de mes),
--   · cierres inmutables y rectificación solo por el administrador,
--   · funciones de informe (resumen, serie, productos, gastos, vendedores),
--   · lista oficial de categorías de gasto (no cambia los gastos ya registrados).
-- No borra datos ni reconstruye tablas. Se puede ejecutar más de una vez.
-- REQUISITO: 06_aplicar_fase8_ventas.sql ya aplicado.
-- Uso: copia TODO este archivo en el SQL Editor y pulsa Run.
-- Resultado esperado al final: 8 filas con ok = true.
-- Después ejecuta supabase/tests/05_pruebas_fase9.sql (no deja datos).
-- =============================================================================
do $$
begin
  if to_regclass('public.sale_payments') is null then
    raise exception 'Falta la Fase 8: ejecuta primero 06_aplicar_fase8_ventas.sql';
  end if;
end $$;

begin;
-- =============================================================================
-- ANNYS · Fase 9: reportes, rentabilidad y cierres mensuales
-- Migración 20261208160000. No borra datos ni reconstruye tablas.
-- Ver DIAGNOSTICO_FASE_9.md (P9-A … P9-E) y DOCUMENTACION_FORMULAS_FINANCIERAS.md
-- =============================================================================

-- -----------------------------------------------------------------------------
-- P9-A. Cobrar saldos de ventas cuyo mes ya está cerrado.
-- recalc_sale_paid marca la transacción; el guardia de ventas deja pasar SOLO el
-- cambio de amount_paid / payment_status (y updated_at). Todo lo demás sigue
-- bloqueado. register_payment / void_payment ya exigen que la FECHA DEL PAGO
-- esté en un mes abierto, así que el cierre del mes de la venta no cambia.
-- (Además, authenticated no tiene UPDATE sobre amount_paid: no puede usar la marca.)
-- -----------------------------------------------------------------------------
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
  perform set_config('annys.recalculo_pago', 'on', true);
  update public.sales set amount_paid = v_paid where id = p_sale_id;
  perform set_config('annys.recalculo_pago', 'off', true);
  return v_paid;
end;
$$;

create or replace function public.guard_sales_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_net numeric(12,2);
  v_solo_pago boolean;
begin
  if public.is_period_closed(old.seller_id, (old.sale_date at time zone 'America/Guayaquil')::date) then
    -- Fase 9: en un mes cerrado solo se admite el recálculo de lo pagado.
    v_solo_pago := coalesce(current_setting('annys.recalculo_pago', true), 'off') = 'on'
      and (to_jsonb(new) - array['amount_paid', 'payment_status', 'updated_at'])
          = (to_jsonb(old) - array['amount_paid', 'payment_status', 'updated_at']);
    if not v_solo_pago then
      raise exception 'El mes de esta venta está cerrado; no se puede modificar' using errcode = '42501';
    end if;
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

-- -----------------------------------------------------------------------------
-- P9-C. Cierres: tipo, rectificación e inmutabilidad.
-- -----------------------------------------------------------------------------
alter table public.monthly_closings
  add column if not exists closing_kind text not null default 'normal',
  add column if not exists rectifies_id uuid references public.monthly_closings(id) on delete restrict,
  add column if not exists rectification_reason text,
  add column if not exists superseded_by uuid references public.monthly_closings(id) on delete restrict;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'monthly_closings_kind_check') then
    alter table public.monthly_closings add constraint monthly_closings_kind_check
      check (closing_kind in ('normal', 'rectification'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'monthly_closings_rectification_check') then
    alter table public.monthly_closings add constraint monthly_closings_rectification_check
      check ((closing_kind = 'normal' and rectifies_id is null and rectification_reason is null)
          or (closing_kind = 'rectification' and rectifies_id is not null
              and char_length(trim(rectification_reason)) between 10 and 1000));
  end if;
end $$;

-- Un solo cierre NORMAL por vendedor y periodo; cada cierre se rectifica una sola vez
-- (las rectificaciones se encadenan: se rectifica siempre el vigente).
drop index if exists public.monthly_closings_seller_period_idx;
create unique index if not exists monthly_closings_normal_unique_idx
  on public.monthly_closings (seller_id, period_start, period_end) where closing_kind = 'normal';
create unique index if not exists monthly_closings_rectifies_unique_idx
  on public.monthly_closings (rectifies_id) where rectifies_id is not null;
create index if not exists monthly_closings_seller_period_lookup_idx
  on public.monthly_closings (seller_id, period_start, period_end);

create or replace function public.guard_monthly_closings_immutable()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    raise exception 'Los cierres mensuales no se pueden eliminar' using errcode = '42501';
  end if;
  -- Única modificación permitida: marcar el cierre como sustituido, desde la rectificación.
  if coalesce(current_setting('annys.rectificando', true), 'off') = 'on'
     and old.superseded_by is null and new.superseded_by is not null
     and (to_jsonb(new) - 'superseded_by') = (to_jsonb(old) - 'superseded_by') then
    return new;
  end if;
  raise exception 'Los cierres mensuales no se pueden modificar; usa una rectificación' using errcode = '42501';
end;
$$;

drop trigger if exists monthly_closings_immutable on public.monthly_closings;
create trigger monthly_closings_immutable
  before update or delete on public.monthly_closings
  for each row execute function public.guard_monthly_closings_immutable();

-- -----------------------------------------------------------------------------
-- P9-E. Categorías de gasto. NOT VALID: no toca las filas existentes
-- (ver supabase/auditoria/07b_normalizar_categorias_gasto.sql, opcional).
-- -----------------------------------------------------------------------------
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'expenses_category_check') then
    alter table public.expenses add constraint expenses_category_check
      check (expense_category in ('Transporte', 'Marketing', 'Empaque e insumos', 'Servicios',
                                  'Comisiones y tarifas', 'Otros')) not valid;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'expenses_description_check') then
    alter table public.expenses add constraint expenses_description_check
      check (char_length(trim(description)) between 3 and 200) not valid;
  end if;
  -- amount ya es numeric(12,2): redondea a 2 decimales. Se limita el máximo por errores de tipeo.
  if not exists (select 1 from pg_constraint where conname = 'expenses_amount_max_check') then
    alter table public.expenses add constraint expenses_amount_max_check
      check (amount <= 100000) not valid;
  end if;
end $$;

create index if not exists expenses_seller_date_idx on public.expenses (seller_id, expense_date);
create index if not exists sale_payments_seller_paid_idx on public.sale_payments (seller_id, paid_at);
create index if not exists sales_seller_date_idx on public.sales (seller_id, sale_date);

-- -----------------------------------------------------------------------------
-- P9-D. Funciones de informe (una sola fuente de verdad para panel, informes y
-- cierres). SECURITY INVOKER: la RLS sigue aplicando. Además validan el alcance:
-- un vendedor solo puede pedir sus datos; el admin, uno o todos (null).
-- Periodos: días completos en America/Guayaquil, [desde 00:00, hasta+1 00:00).
-- -----------------------------------------------------------------------------

-- Devuelve el vendedor efectivo (null = todos, solo admin) o lanza 42501.
create or replace function public.report_scope(p_seller_id uuid)
returns uuid
language plpgsql
stable
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null or not public.is_active_user() then
    raise exception 'Debes iniciar sesión con un usuario activo' using errcode = '42501';
  end if;
  if public.is_admin() then
    return p_seller_id;
  end if;
  if p_seller_id is not null and p_seller_id <> v_uid then
    raise exception 'No puedes consultar datos de otro vendedor' using errcode = '42501';
  end if;
  return v_uid;
end;
$$;

create or replace function public.report_check_range(p_from date, p_to date)
returns void
language plpgsql
immutable
set search_path = ''
as $$
begin
  if p_from is null or p_to is null then
    raise exception 'Indica la fecha inicial y final del periodo';
  end if;
  if p_from > p_to then
    raise exception 'La fecha inicial no puede ser posterior a la final';
  end if;
  if p_to - p_from > 366 then
    raise exception 'El periodo máximo es de 366 días';
  end if;
end;
$$;

-- Ventas del periodo con sus importes netos (base de todos los cálculos).
-- counted = no anulada. Una venta "returned" (devuelta completa) cuenta con neto 0.
create or replace function public.report_sales_base(p_from date, p_to date, p_seller_id uuid)
returns table (
  sale_id uuid, seller_id uuid, sale_date timestamptz, local_date date, sale_status text,
  total numeric, discount numeric, returned numeric, net numeric, amount_paid numeric,
  balance numeric, cost numeric, units integer
)
language sql
stable
set search_path = ''
as $$
  with s as (
    select s.*, (s.sale_date at time zone 'America/Guayaquil')::date as ld
    from public.sales s
    where s.sale_status <> 'cancelled'
      and (p_seller_id is null or s.seller_id = p_seller_id)
      and s.sale_date >= (p_from::timestamp at time zone 'America/Guayaquil')
      and s.sale_date < ((p_to + 1)::timestamp at time zone 'America/Guayaquil')
  ), r as (
    select sr.sale_id, sum(sr.returned_amount) as returned
    from public.sale_returns sr join s on s.id = sr.sale_id
    group by sr.sale_id
  ), it as (
    select si.sale_id,
           sum(si.quantity - coalesce(ri.q, 0))::integer as units,
           sum((si.quantity - coalesce(ri.q, 0)) * si.unit_cost) as cost
    from public.sale_items si
    join s on s.id = si.sale_id
    left join (select sale_item_id, sum(quantity) as q from public.sale_return_items group by sale_item_id) ri
      on ri.sale_item_id = si.id
    group by si.sale_id
  )
  select s.id, s.seller_id, s.sale_date, s.ld, s.sale_status::text, s.total, s.discount,
         case when s.sale_status = 'returned' then s.total else least(coalesce(r.returned, 0), s.total) end,
         case when s.sale_status = 'returned' then 0 else s.total - least(coalesce(r.returned, 0), s.total) end,
         s.amount_paid,
         greatest(case when s.sale_status = 'returned' then 0 else s.total - least(coalesce(r.returned, 0), s.total) end
                  - s.amount_paid, 0),
         case when s.sale_status = 'returned' then 0 else coalesce(it.cost, 0) end,
         case when s.sale_status = 'returned' then 0 else coalesce(it.units, 0) end
  from s left join r on r.sale_id = s.id left join it on it.sale_id = s.id;
$$;

-- Resumen financiero del periodo.
create or replace function public.report_summary(p_from date, p_to date, p_seller_id uuid default null)
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
declare
  v_seller uuid := public.report_scope(p_seller_id);
  v_from_ts timestamptz;
  v_to_ts timestamptz;
  v jsonb;
  v_sales record;
  v_pay record;
  v_exp numeric(12,2);
  v_pending_all numeric(12,2);
  v_cancelled integer;
begin
  perform public.report_check_range(p_from, p_to);
  v_from_ts := p_from::timestamp at time zone 'America/Guayaquil';
  v_to_ts := (p_to + 1)::timestamp at time zone 'America/Guayaquil';

  select count(*) filter (where sale_status = 'completed') as completed,
         count(*) filter (where sale_status = 'returned') as returned_count,
         coalesce(sum(total), 0) as gross, coalesce(sum(returned), 0) as returned,
         coalesce(sum(net), 0) as net, coalesce(sum(cost), 0) as cost,
         coalesce(sum(units), 0) as units, coalesce(sum(discount), 0) as discount,
         coalesce(sum(balance), 0) as pending
    into v_sales
  from public.report_sales_base(p_from, p_to, v_seller);

  select count(*) into v_cancelled from public.sales
  where sale_status = 'cancelled' and (v_seller is null or seller_id = v_seller)
    and sale_date >= v_from_ts and sale_date < v_to_ts;

  select coalesce(sum(amount) filter (where kind = 'payment'), 0) as payments,
         coalesce(sum(amount) filter (where kind = 'refund'), 0) as refunds,
         count(*) filter (where kind = 'payment') as payments_count
    into v_pay
  from public.sale_payments
  where voided_at is null and (v_seller is null or seller_id = v_seller)
    and paid_at >= v_from_ts and paid_at < v_to_ts;

  select coalesce(sum(amount), 0) into v_exp from public.expenses
  where (v_seller is null or seller_id = v_seller) and expense_date between p_from and p_to;

  -- Todo lo que falta por cobrar de ventas hechas hasta el fin del periodo (saldo actual).
  select coalesce(sum(greatest(o.net_total - o.amount_paid, 0)), 0) into v_pending_all
  from public.sales_overview o
  where o.sale_status = 'completed' and (v_seller is null or o.seller_id = v_seller)
    and o.sale_date < v_to_ts;

  v := jsonb_build_object(
    'formula_version', 2,
    'from', p_from, 'to', p_to, 'timezone', 'America/Guayaquil',
    'seller_id', v_seller,
    'sales_count', v_sales.completed + v_sales.returned_count,
    'completed_count', v_sales.completed,
    'returned_count', v_sales.returned_count,
    'cancelled_count', v_cancelled,
    'units_sold', v_sales.units,
    'gross_sales', round(v_sales.gross, 2),
    'returns', round(v_sales.returned, 2),
    'net_sales', round(v_sales.net, 2),
    'discounts', round(v_sales.discount, 2),
    'cost_of_sales', round(v_sales.cost, 2),
    'gross_profit', round(v_sales.net - v_sales.cost, 2),
    'expenses', v_exp,
    'result', round(v_sales.net - v_sales.cost - v_exp, 2),
    'margin_pct', case when v_sales.net > 0 then round((v_sales.net - v_sales.cost) * 100 / v_sales.net, 1) end,
    'avg_ticket', case when v_sales.completed > 0 then round(v_sales.net / v_sales.completed, 2) end,
    'payments', v_pay.payments,
    'refunds', v_pay.refunds,
    'collected', v_pay.payments - v_pay.refunds,
    'payments_count', v_pay.payments_count,
    'pending_period', round(v_sales.pending, 2),
    'pending_total', v_pending_all
  );
  return v;
end;
$$;

-- Serie temporal (día o mes) para los gráficos.
create or replace function public.report_series(p_from date, p_to date, p_seller_id uuid default null,
                                                p_grain text default 'day')
returns table (bucket date, net_sales numeric, cost_of_sales numeric, gross_profit numeric,
               collected numeric, expenses numeric, sales_count integer)
language plpgsql
stable
set search_path = ''
as $$
declare
  v_seller uuid := public.report_scope(p_seller_id);
begin
  perform public.report_check_range(p_from, p_to);
  if p_grain not in ('day', 'month') then
    raise exception 'Agrupación no válida (day o month)';
  end if;
  return query
  with b as (
    select g::date as bucket
    from generate_series(case when p_grain = 'month' then date_trunc('month', p_from) else p_from end,
                         p_to, case when p_grain = 'month' then interval '1 month' else interval '1 day' end) g
  ), s as (
    select case when p_grain = 'month' then date_trunc('month', local_date)::date else local_date end as bk,
           sum(net) as net, sum(cost) as cost, count(*)::integer as n
    from public.report_sales_base(p_from, p_to, v_seller) group by 1
  ), p as (
    select case when p_grain = 'month' then date_trunc('month', (paid_at at time zone 'America/Guayaquil'))::date
                else (paid_at at time zone 'America/Guayaquil')::date end as bk,
           sum(case kind when 'payment' then amount else -amount end) as col
    from public.sale_payments
    where voided_at is null and (v_seller is null or seller_id = v_seller)
      and paid_at >= (p_from::timestamp at time zone 'America/Guayaquil')
      and paid_at < ((p_to + 1)::timestamp at time zone 'America/Guayaquil')
    group by 1
  ), e as (
    select case when p_grain = 'month' then date_trunc('month', expense_date)::date else expense_date end as bk,
           sum(amount) as amt
    from public.expenses
    where (v_seller is null or seller_id = v_seller) and expense_date between p_from and p_to
    group by 1
  )
  select b.bucket, coalesce(s.net, 0), coalesce(s.cost, 0), coalesce(s.net, 0) - coalesce(s.cost, 0),
         coalesce(p.col, 0), coalesce(e.amt, 0), coalesce(s.n, 0)
  from b left join s on s.bk = b.bucket left join p on p.bk = b.bucket left join e on e.bk = b.bucket
  order by b.bucket;
end;
$$;

-- Stock de un producto al final de un instante: stock actual menos los movimientos posteriores.
-- (El stock solo cambia por RPC y cada cambio deja un movimiento.)
create or replace function public.product_stock_at(p_product_id uuid, p_at timestamptz)
returns integer
language sql
stable
set search_path = ''
as $$
  select p.stock - coalesce((
    select sum(case when m.movement_type in ('entry', 'return') then m.quantity
                    when m.movement_type in ('exit', 'sale') then -m.quantity
                    else m.new_stock - m.previous_stock end)
    from public.inventory_movements m
    where m.product_id = p.id and m.created_at >= p_at), 0)::integer
  from public.products p where p.id = p_product_id;
$$;

-- Análisis por producto (incluye productos sin ventas en el periodo).
create or replace function public.report_products(p_from date, p_to date, p_seller_id uuid default null,
                                                  p_category_id uuid default null)
returns table (product_id uuid, product_name text, seller_id uuid, seller_name text,
               category_id uuid, category_name text, active boolean, stock integer, minimum_stock integer,
               cost_price numeric, sale_price numeric, units_sold integer, revenue numeric,
               cost_of_sales numeric, gross_profit numeric, sales_count integer,
               last_sale_date date, days_without_sale integer)
language plpgsql
stable
set search_path = ''
as $$
declare
  v_seller uuid := public.report_scope(p_seller_id);
begin
  perform public.report_check_range(p_from, p_to);
  return query
  with base as (
    select * from public.report_sales_base(p_from, p_to, v_seller) where sale_status = 'completed'
  ), lines as (
    -- Ingreso neto por línea: (importe − devuelto) × (total/subtotal) para repartir el descuento.
    select si.product_id,
           (si.quantity - coalesce(ri.q, 0)) as units,
           (si.line_total - coalesce(ri.amt, 0)) * case when s.subtotal > 0 then s.total / s.subtotal else 1 end as revenue,
           (si.quantity - coalesce(ri.q, 0)) * si.unit_cost as cost,
           si.sale_id
    from public.sale_items si
    join base b on b.sale_id = si.sale_id
    join public.sales s on s.id = si.sale_id
    left join (select sale_item_id, sum(quantity) as q, sum(line_total) as amt
               from public.sale_return_items group by sale_item_id) ri on ri.sale_item_id = si.id
  ), agg as (
    select l.product_id, sum(l.units)::integer as units, sum(l.revenue) as revenue, sum(l.cost) as cost,
           count(distinct l.sale_id)::integer as n
    from lines l group by l.product_id
  ), last_sale as (
    select si.product_id, max((s.sale_date at time zone 'America/Guayaquil')::date) as d
    from public.sale_items si join public.sales s on s.id = si.sale_id
    where s.sale_status = 'completed' and (v_seller is null or s.seller_id = v_seller)
      and s.sale_date < ((p_to + 1)::timestamp at time zone 'America/Guayaquil')
    group by si.product_id
  )
  select p.id, p.name::text, p.seller_id, pr.full_name::text, p.category_id, c.name::text, p.active,
         p.stock, p.minimum_stock, p.cost_price, p.sale_price,
         coalesce(a.units, 0), round(coalesce(a.revenue, 0), 2), round(coalesce(a.cost, 0), 2),
         round(coalesce(a.revenue, 0) - coalesce(a.cost, 0), 2), coalesce(a.n, 0),
         ls.d, case when ls.d is null then null else (p_to - ls.d) end
  from public.products p
  left join agg a on a.product_id = p.id
  left join last_sale ls on ls.product_id = p.id
  left join public.categories c on c.id = p.category_id
  left join public.profiles pr on pr.id = p.seller_id
  where (v_seller is null or p.seller_id = v_seller)
    and (p_category_id is null or p.category_id = p_category_id)
    and (p.created_at < ((p_to + 1)::timestamp at time zone 'America/Guayaquil') or a.product_id is not null)
  order by coalesce(a.units, 0) desc, p.name;
end;
$$;

-- Gastos por categoría.
create or replace function public.report_expenses(p_from date, p_to date, p_seller_id uuid default null)
returns table (category text, total numeric, expenses_count integer)
language plpgsql
stable
set search_path = ''
as $$
declare
  v_seller uuid := public.report_scope(p_seller_id);
begin
  perform public.report_check_range(p_from, p_to);
  return query
  select coalesce(e.expense_category, 'Sin categoría')::text, sum(e.amount), count(*)::integer
  from public.expenses e
  where (v_seller is null or e.seller_id = v_seller) and e.expense_date between p_from and p_to
  group by 1 order by 2 desc;
end;
$$;

-- Comparativa de vendedores: solo administrador.
create or replace function public.report_sellers(p_from date, p_to date)
returns table (seller_id uuid, seller_name text, role text, active boolean, summary jsonb)
language plpgsql
stable
set search_path = ''
as $$
begin
  perform public.report_scope(null);
  if not public.is_admin() then
    raise exception 'Solo el administrador puede comparar vendedores' using errcode = '42501';
  end if;
  perform public.report_check_range(p_from, p_to);
  return query
  select pr.id, pr.full_name::text, pr.role::text, pr.active, public.report_summary(p_from, p_to, pr.id)
  from public.profiles pr
  where pr.role in ('seller', 'admin')
  order by pr.full_name;
end;
$$;

-- -----------------------------------------------------------------------------
-- P9-B. Cierre v2. Cifras calculadas con las mismas funciones de informe.
-- closing_figures es interna (sin permisos para authenticated).
-- -----------------------------------------------------------------------------
create or replace function public.closing_figures(p_seller_id uuid, p_start date, p_end date)
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
declare
  v_sum jsonb := public.report_summary(p_start, p_end, p_seller_id);
  v_end_ts timestamptz := (p_end + 1)::timestamp at time zone 'America/Guayaquil';
  v_pending numeric(12,2);
  v_inv record;
  v_products jsonb;
  v_expcat jsonb;
begin
  -- Saldo de las ventas del mes al cierre del último día (pagos hasta esa hora).
  select coalesce(sum(greatest(b.net - coalesce((
           select sum(case p.kind when 'payment' then p.amount else -p.amount end)
           from public.sale_payments p
           where p.sale_id = b.sale_id and p.voided_at is null and p.paid_at < v_end_ts), 0), 0)), 0)
    into v_pending
  from public.report_sales_base(p_start, p_end, p_seller_id) b
  where b.sale_status = 'completed';

  -- Inventario al final del periodo (stock reconstruido con los movimientos).
  select count(*) as registered,
         count(*) filter (where x.active) as active_count,
         coalesce(sum(x.st), 0) as units,
         count(*) filter (where x.active and x.st = 0) as out_of_stock,
         count(*) filter (where x.active and x.st > 0 and x.st <= x.minimum_stock) as low_stock,
         coalesce(sum(x.st * x.cost_price), 0) as value
    into v_inv
  from (select p.active, p.minimum_stock, p.cost_price, public.product_stock_at(p.id, v_end_ts) as st
        from public.products p
        where p.seller_id = p_seller_id and p.created_at < v_end_ts) x;

  select coalesce(jsonb_agg(jsonb_build_object(
           'product_id', r.product_id, 'product_name', r.product_name, 'units', r.units_sold,
           'revenue', r.revenue, 'cost', r.cost_of_sales, 'profit', r.gross_profit)
           order by r.units_sold desc, r.revenue desc), '[]'::jsonb)
    into v_products
  from public.report_products(p_start, p_end, p_seller_id) r
  where r.units_sold > 0;

  select coalesce(jsonb_object_agg(e.category, e.total), '{}'::jsonb) into v_expcat
  from public.report_expenses(p_start, p_end, p_seller_id) e;

  return v_sum || jsonb_build_object(
    'generated_at', now(),
    'pending_at_period_end', v_pending,
    'inventory', jsonb_build_object(
      'products_registered', v_inv.registered, 'products_active', v_inv.active_count,
      'units_in_stock', v_inv.units, 'out_of_stock', v_inv.out_of_stock,
      'low_stock', v_inv.low_stock, 'value_at_cost', round(v_inv.value, 2),
      'note', 'Stock al fin del periodo; valor con el costo vigente al cerrar'),
    'products', v_products,
    'expenses_by_category', v_expcat,
    -- Claves de la versión 1 (compatibilidad con pantallas anteriores).
    'units_sold', v_sum -> 'units_sold',
    'total_discount', v_sum -> 'discounts',
    'cancelled_or_returned_count', (v_sum ->> 'cancelled_count')::int + (v_sum ->> 'returned_count')::int,
    'top_products', (select coalesce(jsonb_agg(t), '[]'::jsonb) from
                      (select * from jsonb_array_elements(v_products) limit 5) s(t)),
    'products_low_stock', v_inv.low_stock
  );
end;
$$;

-- Fila de cierre a partir de las cifras (usada por cierre, vista previa y rectificación).
create or replace function public.closing_period(p_year integer, p_month integer, out v_start date, out v_end date)
language plpgsql
immutable
set search_path = ''
as $$
begin
  if p_month is null or p_year is null or p_month not between 1 and 12 or p_year not between 2020 and 2100 then
    raise exception 'Mes o año no válido';
  end if;
  v_start := make_date(p_year, p_month, 1);
  v_end := (v_start + interval '1 month' - interval '1 day')::date;
end;
$$;

create or replace function public.close_month_check(p_year integer, p_month integer, p_seller_id uuid)
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_seller uuid := coalesce(p_seller_id, v_uid);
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
  return v_seller;
end;
$$;

-- Vista previa del cierre (no guarda nada).
create or replace function public.preview_month_closing(p_year integer, p_month integer, p_seller_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_seller uuid := public.close_month_check(p_year, p_month, p_seller_id);
  v_p record;
  v_today date := (now() at time zone 'America/Guayaquil')::date;
begin
  select * into v_p from public.closing_period(p_year, p_month);
  return public.closing_figures(v_seller, v_p.v_start, v_p.v_end) || jsonb_build_object(
    'can_close', v_p.v_end < v_today and not exists (
        select 1 from public.monthly_closings mc where mc.seller_id = v_seller
          and mc.period_start <= v_p.v_end and mc.period_end >= v_p.v_start),
    'already_closed', exists (select 1 from public.monthly_closings mc where mc.seller_id = v_seller
          and mc.period_start <= v_p.v_end and mc.period_end >= v_p.v_start),
    'month_finished', v_p.v_end < v_today);
end;
$$;

create or replace function public.close_month(p_year integer, p_month integer, p_seller_id uuid default null)
returns public.monthly_closings
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_seller uuid := public.close_month_check(p_year, p_month, p_seller_id);
  v_p record;
  v_today date := (now() at time zone 'America/Guayaquil')::date;
  v_f jsonb;
  v_row public.monthly_closings;
begin
  select * into v_p from public.closing_period(p_year, p_month);
  if v_p.v_end >= v_today then
    raise exception 'Solo se pueden cerrar meses que ya terminaron (fin del periodo: %)', v_p.v_end;
  end if;
  -- Evita dos cierres simultáneos del mismo vendedor.
  perform pg_advisory_xact_lock(hashtext('annys_cierre_' || v_seller::text));
  if exists (select 1 from public.monthly_closings
             where seller_id = v_seller and period_start <= v_p.v_end and period_end >= v_p.v_start) then
    raise exception 'Ese mes ya está cerrado para este vendedor';
  end if;

  v_f := public.closing_figures(v_seller, v_p.v_start, v_p.v_end);

  insert into public.monthly_closings
    (seller_id, period_start, period_end, total_sales, total_cost, gross_profit, total_expenses,
     net_profit, amount_collected, amount_pending, inventory_value, snapshot, closed_by, closing_kind)
  values
    (v_seller, v_p.v_start, v_p.v_end, (v_f ->> 'net_sales')::numeric, (v_f ->> 'cost_of_sales')::numeric,
     (v_f ->> 'gross_profit')::numeric, (v_f ->> 'expenses')::numeric, (v_f ->> 'result')::numeric,
     (v_f ->> 'payments')::numeric, (v_f ->> 'pending_at_period_end')::numeric,
     (v_f -> 'inventory' ->> 'value_at_cost')::numeric, v_f, v_uid, 'normal')
  returning * into v_row;
  return v_row;
end;
$$;

-- Rectificación: solo admin. Conserva el original y crea uno nuevo con los datos actuales.
create or replace function public.rectify_month_closing(p_closing_id uuid, p_reason text)
returns public.monthly_closings
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_old public.monthly_closings;
  v_f jsonb;
  v_row public.monthly_closings;
begin
  if v_uid is null or not public.is_active_user() or not public.is_admin() then
    raise exception 'Solo el administrador puede rectificar un cierre' using errcode = '42501';
  end if;
  if p_reason is null or char_length(trim(p_reason)) < 10 then
    raise exception 'Explica el motivo de la rectificación (mínimo 10 caracteres)';
  end if;
  if char_length(trim(p_reason)) > 1000 then
    raise exception 'El motivo admite como máximo 1000 caracteres';
  end if;
  select * into v_old from public.monthly_closings where id = p_closing_id for update;
  if not found then
    raise exception 'El cierre no existe';
  end if;
  if v_old.superseded_by is not null then
    raise exception 'Ese cierre ya fue rectificado; rectifica el cierre vigente';
  end if;

  v_f := public.closing_figures(v_old.seller_id, v_old.period_start, v_old.period_end)
         || jsonb_build_object('rectifies', v_old.id, 'previous', jsonb_build_object(
              'total_sales', v_old.total_sales, 'total_cost', v_old.total_cost,
              'total_expenses', v_old.total_expenses, 'net_profit', v_old.net_profit,
              'amount_collected', v_old.amount_collected, 'amount_pending', v_old.amount_pending,
              'inventory_value', v_old.inventory_value));

  insert into public.monthly_closings
    (seller_id, period_start, period_end, total_sales, total_cost, gross_profit, total_expenses,
     net_profit, amount_collected, amount_pending, inventory_value, snapshot, closed_by,
     closing_kind, rectifies_id, rectification_reason)
  values
    (v_old.seller_id, v_old.period_start, v_old.period_end, (v_f ->> 'net_sales')::numeric,
     (v_f ->> 'cost_of_sales')::numeric, (v_f ->> 'gross_profit')::numeric, (v_f ->> 'expenses')::numeric,
     (v_f ->> 'result')::numeric, (v_f ->> 'payments')::numeric, (v_f ->> 'pending_at_period_end')::numeric,
     (v_f -> 'inventory' ->> 'value_at_cost')::numeric, v_f, v_uid,
     'rectification', v_old.id, trim(p_reason))
  returning * into v_row;

  perform set_config('annys.rectificando', 'on', true);
  update public.monthly_closings set superseded_by = v_row.id where id = v_old.id;
  perform set_config('annys.rectificando', 'off', true);
  return v_row;
end;
$$;

-- -----------------------------------------------------------------------------
-- Permisos. Nada para anon. closing_figures / close_month_check son internas.
-- -----------------------------------------------------------------------------
revoke all on function public.report_scope(uuid) from public, anon;
revoke all on function public.report_check_range(date, date) from public, anon;
revoke all on function public.report_sales_base(date, date, uuid) from public, anon;
revoke all on function public.report_summary(date, date, uuid) from public, anon;
revoke all on function public.report_series(date, date, uuid, text) from public, anon;
revoke all on function public.product_stock_at(uuid, timestamptz) from public, anon;
revoke all on function public.report_products(date, date, uuid, uuid) from public, anon;
revoke all on function public.report_expenses(date, date, uuid) from public, anon;
revoke all on function public.report_sellers(date, date) from public, anon;
revoke all on function public.closing_figures(uuid, date, date) from public, anon, authenticated;
revoke all on function public.closing_period(integer, integer) from public, anon;
revoke all on function public.close_month_check(integer, integer, uuid) from public, anon, authenticated;
revoke all on function public.preview_month_closing(integer, integer, uuid) from public, anon;
revoke all on function public.close_month(integer, integer, uuid) from public, anon;
revoke all on function public.rectify_month_closing(uuid, text) from public, anon;
revoke all on function public.guard_monthly_closings_immutable() from public, anon, authenticated;

grant execute on function public.report_scope(uuid), public.report_check_range(date, date),
  public.report_sales_base(date, date, uuid), public.report_summary(date, date, uuid),
  public.report_series(date, date, uuid, text), public.product_stock_at(uuid, timestamptz),
  public.report_products(date, date, uuid, uuid), public.report_expenses(date, date, uuid),
  public.report_sellers(date, date), public.closing_period(integer, integer),
  public.preview_month_closing(integer, integer, uuid), public.close_month(integer, integer, uuid),
  public.rectify_month_closing(uuid, text)
to authenticated;
commit;

-- Avisa a la API (PostgREST) para que vea las funciones nuevas.
notify pgrst, 'reload schema';

-- Verificación (solo lectura)
select 'Funciones de informe disponibles solo con sesión' as comprobacion,
       has_function_privilege('authenticated', 'public.report_summary(date, date, uuid)', 'execute')
       and has_function_privilege('authenticated', 'public.report_products(date, date, uuid, uuid)', 'execute')
       and has_function_privilege('authenticated', 'public.report_sellers(date, date)', 'execute')
       and not has_function_privilege('anon', 'public.report_summary(date, date, uuid)', 'execute') as ok
union all
select 'Las funciones de informe respetan la RLS (security invoker)',
       not exists (select 1 from pg_proc where pronamespace = 'public'::regnamespace and prosecdef
                   and proname in ('report_summary', 'report_series', 'report_products', 'report_expenses', 'report_sellers'))
union all
select 'Cierre, vista previa y rectificación disponibles; cálculo interno cerrado',
       has_function_privilege('authenticated', 'public.close_month(integer, integer, uuid)', 'execute')
       and has_function_privilege('authenticated', 'public.preview_month_closing(integer, integer, uuid)', 'execute')
       and has_function_privilege('authenticated', 'public.rectify_month_closing(uuid, text)', 'execute')
       and not has_function_privilege('authenticated', 'public.closing_figures(uuid, date, date)', 'execute')
union all
select 'Cierres inmutables (trigger) y la app solo puede leerlos',
       exists (select 1 from pg_trigger where tgname = 'monthly_closings_immutable')
       and not has_table_privilege('authenticated', 'public.monthly_closings', 'update')
       and not has_table_privilege('authenticated', 'public.monthly_closings', 'delete')
union all
select 'Un solo cierre normal por vendedor y periodo',
       exists (select 1 from pg_indexes where indexname = 'monthly_closings_normal_unique_idx')
union all
select 'Columnas de rectificación en monthly_closings',
       (select count(*) from information_schema.columns where table_schema = 'public' and table_name = 'monthly_closings'
          and column_name in ('closing_kind', 'rectifies_id', 'rectification_reason', 'superseded_by')) = 4
union all
select 'Categorías de gasto restringidas para gastos nuevos',
       exists (select 1 from pg_constraint where conname = 'expenses_category_check')
union all
select 'Gastos existentes con categoría fuera de la lista (informativo; ver 07b): '
         || coalesce((select string_agg(distinct expense_category, ', ') from public.expenses
                      where expense_category is not null and expense_category not in
                        ('Transporte', 'Marketing', 'Empaque e insumos', 'Servicios', 'Comisiones y tarifas', 'Otros')), 'ninguno'),
       true;
