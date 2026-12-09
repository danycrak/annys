-- =============================================================================
-- ANNYS · Corrección P14 · Cierre mensual
-- Usa las columnas reales de monthly_closings (period_start, period_end,
-- amount_collected, amount_pending, snapshot, closed_by). Zona: America/Guayaquil.
-- =============================================================================

-- ¿La fecha cae dentro de un periodo cerrado de ese vendedor?
create or replace function public.is_period_closed(p_seller_id uuid, p_date date)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.monthly_closings mc
    where mc.seller_id = p_seller_id
      and p_date between mc.period_start and mc.period_end
  );
$$;

revoke execute on function public.is_period_closed(uuid, date) from public, anon;
grant execute on function public.is_period_closed(uuid, date) to authenticated;

-- Cierra un mes: guarda la fotografía de ventas, costos, gastos e inventario.
-- Vendedor: solo su propio mes. Admin: el de cualquiera (p_seller_id).
create or replace function public.close_month(p_year integer, p_month integer, p_seller_id uuid default null)
returns public.monthly_closings
language plpgsql
security definer
set search_path = ''
as $$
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
  select coalesce(sum(total), 0), coalesce(sum(amount_paid), 0), coalesce(sum(total - amount_paid), 0)
    into v_sales, v_collected, v_pending
  from s;

  select coalesce(sum(si.quantity * si.unit_cost), 0) into v_cost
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
    'units_sold', (select coalesce(sum(si.quantity), 0) from public.sale_items si join public.sales s on s.id = si.sale_id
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
$$;

revoke execute on function public.close_month(integer, integer, uuid) from public, anon;
grant execute on function public.close_month(integer, integer, uuid) to authenticated;

-- Gastos: no se crean, editan ni borran en un mes cerrado.
create or replace function public.guard_expenses_closed_period()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op in ('UPDATE', 'DELETE') and public.is_period_closed(old.seller_id, old.expense_date) then
    raise exception 'El mes de este gasto está cerrado; no se puede modificar' using errcode = '42501';
  end if;
  if tg_op in ('INSERT', 'UPDATE') and public.is_period_closed(new.seller_id, new.expense_date) then
    raise exception 'No se pueden registrar gastos en un mes cerrado' using errcode = '42501';
  end if;
  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

revoke execute on function public.guard_expenses_closed_period() from public, anon, authenticated;

drop trigger if exists expenses_guard_closed_period on public.expenses;
create trigger expenses_guard_closed_period
  before insert or update or delete on public.expenses
  for each row execute function public.guard_expenses_closed_period();
