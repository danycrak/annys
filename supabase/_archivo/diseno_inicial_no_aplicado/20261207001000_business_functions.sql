-- =============================================================================
-- ANNYS · Migración 10 · Funciones de negocio (RPC transaccionales)
-- =============================================================================
-- Cada función se ejecuta en UNA transacción: o se guarda todo o no se guarda nada.
-- Son SECURITY DEFINER, por eso validan explícitamente quién llama y qué puede tocar.
-- Desde React se llaman con supabase.rpc('nombre', { ...parámetros }).

-- Comprueba que haya un usuario activo y devuelve su id.
create or replace function public.require_active_user()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_active_user() then
    raise exception 'Debes iniciar sesión con un usuario activo' using errcode = '42501';
  end if;
  return auth.uid();
end;
$$;

-- -----------------------------------------------------------------------------
-- adjust_inventory: entrada, salida o ajuste manual de stock.
--   in          → p_quantity = unidades que entran (> 0)
--   out         → p_quantity = unidades que salen (> 0)
--   adjustment  → p_quantity = stock contado físicamente (nuevo valor absoluto, >= 0)
-- -----------------------------------------------------------------------------
create or replace function public.adjust_inventory(
  p_product_id     uuid,
  p_movement_type  public.movement_type,
  p_quantity       integer,
  p_description    text default null
)
returns public.inventory_movements
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public.require_active_user();
  v_product public.products;
  v_delta integer;
  v_new integer;
  v_movement public.inventory_movements;
begin
  if p_movement_type not in ('in', 'out', 'adjustment') then
    raise exception 'Tipo de movimiento no permitido aquí. Las ventas y devoluciones usan create_sale y refund_sale';
  end if;
  if p_quantity is null or p_quantity < 0 or (p_movement_type <> 'adjustment' and p_quantity = 0) then
    raise exception 'Cantidad inválida';
  end if;
  if p_movement_type in ('out', 'adjustment') and coalesce(trim(p_description), '') = '' then
    raise exception 'Indica el motivo de la salida o del ajuste';
  end if;

  select * into v_product from public.products where id = p_product_id for update;
  if not found or (v_product.seller_id <> v_uid and not public.is_admin()) then
    raise exception 'Producto no encontrado' using errcode = '42501';
  end if;

  v_delta := case p_movement_type
    when 'in' then p_quantity
    when 'out' then -p_quantity
    else p_quantity - v_product.stock
  end;
  v_new := v_product.stock + v_delta;

  if v_delta = 0 then
    raise exception 'El stock contado es igual al actual; no hay nada que ajustar';
  end if;
  if v_new < 0 then
    raise exception 'Stock insuficiente: disponible %, solicitado %', v_product.stock, p_quantity;
  end if;

  perform set_config('annys.stock_rpc', 'on', true);
  update public.products set stock = v_new where id = p_product_id;
  perform set_config('annys.stock_rpc', 'off', true);

  insert into public.inventory_movements
    (product_id, seller_id, movement_type, quantity, previous_stock, new_stock, description)
  values
    (p_product_id, v_product.seller_id, p_movement_type, v_delta, v_product.stock, v_new, nullif(trim(p_description), ''))
  returning * into v_movement;

  return v_movement;
end;
$$;

-- -----------------------------------------------------------------------------
-- create_sale: registra una venta completa (cabecera + detalle + inventario).
-- p_items: [{"product_id": "...", "quantity": 2, "unit_sale_price": 15.50}, ...]
--          unit_sale_price es opcional (por defecto, el precio actual del producto).
-- p_client_request_id: UUID generado por la app. Si se reenvía la misma petición,
--          devuelve la venta ya creada y NO descuenta stock dos veces.
-- p_seller_id: solo el admin puede registrar una venta a nombre de otro vendedor.
-- -----------------------------------------------------------------------------
create or replace function public.create_sale(
  p_client_request_id  uuid,
  p_items              jsonb,
  p_customer_name      text default null,
  p_customer_phone     text default null,
  p_sale_date          timestamptz default now(),
  p_discount           numeric default 0,
  p_amount_paid        numeric default 0,
  p_payment_method     text default null,
  p_notes              text default null,
  p_seller_id          uuid default null
)
returns public.sales
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public.require_active_user();
  v_seller uuid;
  v_sale public.sales;
  v_item record;
  v_subtotal numeric(12, 2) := 0;
  v_count integer;
  v_sale_date timestamptz := coalesce(p_sale_date, now());
begin
  if p_client_request_id is null then
    raise exception 'Falta client_request_id';
  end if;

  -- Vendedor de la venta
  if p_seller_id is not null and p_seller_id <> v_uid then
    if not public.is_admin() then
      raise exception 'No puedes registrar ventas de otro vendedor' using errcode = '42501';
    end if;
    v_seller := p_seller_id;
  else
    v_seller := v_uid;
  end if;

  -- ¿Ya se registró esta misma petición? (reintento por error de conexión)
  select * into v_sale from public.sales
  where seller_id = v_seller and client_request_id = p_client_request_id;
  if found then
    return v_sale;
  end if;

  -- Validaciones de cabecera
  if v_sale_date > now() + interval '1 day' then
    raise exception 'La fecha de la venta no puede estar en el futuro';
  end if;
  if public.is_period_closed(v_seller, (v_sale_date at time zone public.business_timezone())::date) then
    raise exception 'El mes de esa fecha ya está cerrado';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'La venta debe tener al menos un producto';
  end if;

  -- Normalizar el detalle en una tabla temporal
  drop table if exists pg_temp.annys_sale_lines;
  create temp table annys_sale_lines (
    product_id uuid primary key,
    quantity integer not null,
    unit_sale_price numeric(12, 2)
  ) on commit drop;

  begin
    insert into pg_temp.annys_sale_lines (product_id, quantity, unit_sale_price)
    select (e ->> 'product_id')::uuid,
           (e ->> 'quantity')::integer,
           (e ->> 'unit_sale_price')::numeric
    from jsonb_array_elements(p_items) e;
  exception
    when unique_violation then
      raise exception 'Un mismo producto aparece dos veces en la venta';
    when invalid_text_representation or numeric_value_out_of_range then
      raise exception 'Formato de productos inválido';
  end;

  if exists (select 1 from pg_temp.annys_sale_lines
             where product_id is null or quantity is null or quantity <= 0
                or (unit_sale_price is not null and unit_sale_price < 0)) then
    raise exception 'Cada producto necesita product_id, una cantidad mayor que cero y un precio no negativo';
  end if;

  -- Bloquear los productos (orden fijo para evitar bloqueos cruzados) y validar
  perform 1 from public.products p
  where p.id in (select product_id from pg_temp.annys_sale_lines)
  order by p.id
  for update;

  select count(*) into v_count
  from pg_temp.annys_sale_lines l
  join public.products p on p.id = l.product_id and p.seller_id = v_seller;
  if v_count <> (select count(*) from pg_temp.annys_sale_lines) then
    raise exception 'Hay productos que no existen o no pertenecen a este vendedor' using errcode = '42501';
  end if;

  for v_item in
    select p.name, p.stock, l.quantity
    from pg_temp.annys_sale_lines l join public.products p on p.id = l.product_id
    where p.stock < l.quantity
  loop
    raise exception 'Stock insuficiente para "%": disponible %, solicitado %', v_item.name, v_item.stock, v_item.quantity;
  end loop;

  select coalesce(sum(l.quantity * coalesce(l.unit_sale_price, p.sale_price)), 0)
    into v_subtotal
  from pg_temp.annys_sale_lines l join public.products p on p.id = l.product_id;

  if coalesce(p_discount, 0) < 0 or coalesce(p_discount, 0) > v_subtotal then
    raise exception 'El descuento debe estar entre 0 y el subtotal (%)', v_subtotal;
  end if;
  if coalesce(p_amount_paid, 0) < 0 or coalesce(p_amount_paid, 0) > v_subtotal - coalesce(p_discount, 0) then
    raise exception 'El monto pagado debe estar entre 0 y el total';
  end if;

  -- Cabecera (ON CONFLICT cubre dos peticiones idénticas simultáneas)
  insert into public.sales (
    seller_id, client_request_id, customer_name, customer_phone, sale_date,
    subtotal, discount, total, amount_paid, payment_method, notes
  ) values (
    v_seller, p_client_request_id, nullif(trim(p_customer_name), ''), nullif(trim(p_customer_phone), ''), v_sale_date,
    v_subtotal, coalesce(p_discount, 0), v_subtotal - coalesce(p_discount, 0), coalesce(p_amount_paid, 0),
    p_payment_method, nullif(trim(p_notes), '')
  )
  on conflict (seller_id, client_request_id) do nothing
  returning * into v_sale;

  if v_sale.id is null then
    select * into v_sale from public.sales
    where seller_id = v_seller and client_request_id = p_client_request_id;
    return v_sale;
  end if;

  -- Detalle con copia histórica de nombre, precio y costo
  insert into public.sale_items (sale_id, product_id, product_name, quantity, unit_sale_price, unit_cost_price)
  select v_sale.id, p.id, p.name, l.quantity, coalesce(l.unit_sale_price, p.sale_price), p.cost_price
  from pg_temp.annys_sale_lines l join public.products p on p.id = l.product_id;

  -- Movimientos de inventario y descuento de stock
  insert into public.inventory_movements
    (product_id, seller_id, movement_type, quantity, previous_stock, new_stock, description, reference_id)
  select p.id, v_seller, 'sale', -l.quantity, p.stock, p.stock - l.quantity, 'Venta ' || v_sale.sale_number, v_sale.id
  from pg_temp.annys_sale_lines l join public.products p on p.id = l.product_id;

  perform set_config('annys.stock_rpc', 'on', true);
  update public.products p
  set stock = p.stock - l.quantity
  from pg_temp.annys_sale_lines l
  where p.id = l.product_id;
  perform set_config('annys.stock_rpc', 'off', true);

  return v_sale;
end;
$$;

-- -----------------------------------------------------------------------------
-- refund_sale: devolución total de una venta. Repone el stock y marca la venta
-- como 'refunded'. La venta no se borra: queda en el historial.
-- -----------------------------------------------------------------------------
create or replace function public.refund_sale(p_sale_id uuid, p_reason text)
returns public.sales
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public.require_active_user();
  v_sale public.sales;
begin
  if coalesce(trim(p_reason), '') = '' then
    raise exception 'Indica el motivo de la devolución';
  end if;

  select * into v_sale from public.sales where id = p_sale_id for update;
  if not found or (v_sale.seller_id <> v_uid and not public.is_admin()) then
    raise exception 'Venta no encontrada' using errcode = '42501';
  end if;
  if v_sale.payment_status = 'refunded' then
    raise exception 'La venta % ya fue devuelta', v_sale.sale_number;
  end if;

  perform 1 from public.products
  where id in (select product_id from public.sale_items where sale_id = p_sale_id)
  order by id
  for update;

  insert into public.inventory_movements
    (product_id, seller_id, movement_type, quantity, previous_stock, new_stock, description, reference_id)
  select p.id, v_sale.seller_id, 'return', i.quantity, p.stock, p.stock + i.quantity,
         'Devolución ' || v_sale.sale_number || ': ' || trim(p_reason), v_sale.id
  from public.sale_items i join public.products p on p.id = i.product_id
  where i.sale_id = p_sale_id;

  perform set_config('annys.stock_rpc', 'on', true);
  update public.products p
  set stock = p.stock + i.quantity
  from public.sale_items i
  where i.sale_id = p_sale_id and p.id = i.product_id;

  update public.sales
  set payment_status = 'refunded', refunded_at = now(), refund_reason = trim(p_reason)
  where id = p_sale_id
  returning * into v_sale;
  perform set_config('annys.stock_rpc', 'off', true);

  return v_sale;
end;
$$;

-- -----------------------------------------------------------------------------
-- close_month: guarda la fotografía del mes de un vendedor. Solo meses terminados.
-- Una vez cerrado, no se pueden registrar ventas ni gastos con fecha de ese mes.
-- -----------------------------------------------------------------------------
create or replace function public.close_month(
  p_year       integer,
  p_month      integer,
  p_seller_id  uuid default null
)
returns public.monthly_closings
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public.require_active_user();
  v_seller uuid := coalesce(p_seller_id, v_uid);
  v_tz text := public.business_timezone();
  v_start date;
  v_end date;
  v_closing public.monthly_closings;
  v_sales numeric := 0;
  v_units integer := 0;
  v_cost numeric := 0;
  v_expenses numeric := 0;
  v_pending numeric := 0;
  v_inventory numeric := 0;
  v_data jsonb;
begin
  if v_seller <> v_uid and not public.is_admin() then
    raise exception 'No puedes cerrar el mes de otro vendedor' using errcode = '42501';
  end if;
  if p_month not between 1 and 12 or p_year not between 2024 and 2100 then
    raise exception 'Periodo inválido';
  end if;

  v_start := make_date(p_year, p_month, 1);
  v_end := (v_start + interval '1 month')::date;

  if (now() at time zone v_tz)::date < v_end then
    raise exception 'Solo se pueden cerrar meses que ya terminaron';
  end if;
  if public.is_period_closed(v_seller, v_start) then
    raise exception 'El mes %/% ya está cerrado', lpad(p_month::text, 2, '0'), p_year;
  end if;

  -- Ventas del mes (las devueltas no cuentan)
  select coalesce(sum(s.total), 0), coalesce(sum(s.total - s.amount_paid), 0)
    into v_sales, v_pending
  from public.sales s
  where s.seller_id = v_seller
    and s.payment_status <> 'refunded'
    and (s.sale_date at time zone v_tz)::date >= v_start
    and (s.sale_date at time zone v_tz)::date < v_end;

  select coalesce(sum(i.quantity), 0), coalesce(sum(i.total_cost), 0)
    into v_units, v_cost
  from public.sale_items i join public.sales s on s.id = i.sale_id
  where s.seller_id = v_seller
    and s.payment_status <> 'refunded'
    and (s.sale_date at time zone v_tz)::date >= v_start
    and (s.sale_date at time zone v_tz)::date < v_end;

  select coalesce(sum(e.amount), 0) into v_expenses
  from public.expenses e
  where e.seller_id = v_seller and e.expense_date >= v_start and e.expense_date < v_end;

  select coalesce(sum(p.stock * p.cost_price), 0) into v_inventory
  from public.products p
  where p.seller_id = v_seller;

  -- Detalle adicional para reportes
  select jsonb_build_object(
    'period', to_char(v_start, 'YYYY-MM'),
    'timezone', v_tz,
    'sales_count', (select count(*) from public.sales s
                    where s.seller_id = v_seller and s.payment_status <> 'refunded'
                      and (s.sale_date at time zone v_tz)::date >= v_start
                      and (s.sale_date at time zone v_tz)::date < v_end),
    'refunded_count', (select count(*) from public.sales s
                       where s.seller_id = v_seller and s.payment_status = 'refunded'
                         and (s.sale_date at time zone v_tz)::date >= v_start
                         and (s.sale_date at time zone v_tz)::date < v_end),
    'top_products', coalesce((
      select jsonb_agg(t order by t.units desc)
      from (
        select i.product_id, max(i.product_name) as name, sum(i.quantity) as units,
               sum(i.subtotal) as revenue, sum(i.subtotal - i.total_cost) as margin
        from public.sale_items i join public.sales s on s.id = i.sale_id
        where s.seller_id = v_seller and s.payment_status <> 'refunded'
          and (s.sale_date at time zone v_tz)::date >= v_start
          and (s.sale_date at time zone v_tz)::date < v_end
        group by i.product_id
        order by units desc
        limit 10
      ) t), '[]'::jsonb),
    'by_payment_method', coalesce((
      select jsonb_object_agg(coalesce(m.payment_method, 'unspecified'), m.total)
      from (
        select s.payment_method, sum(s.total) as total
        from public.sales s
        where s.seller_id = v_seller and s.payment_status <> 'refunded'
          and (s.sale_date at time zone v_tz)::date >= v_start
          and (s.sale_date at time zone v_tz)::date < v_end
        group by s.payment_method
      ) m), '{}'::jsonb),
    'expenses_by_category', coalesce((
      select jsonb_object_agg(g.category, g.total)
      from (
        select e.category, sum(e.amount) as total
        from public.expenses e
        where e.seller_id = v_seller and e.expense_date >= v_start and e.expense_date < v_end
        group by e.category
      ) g), '{}'::jsonb)
  ) into v_data;

  insert into public.monthly_closings (
    seller_id, year, month, total_sales, total_units_sold, total_cost, gross_profit,
    total_expenses, net_profit, pending_payments, inventory_value, closing_data
  ) values (
    v_seller, p_year, p_month, v_sales, v_units, v_cost, v_sales - v_cost,
    v_expenses, v_sales - v_cost - v_expenses, v_pending, v_inventory, v_data
  )
  returning * into v_closing;

  return v_closing;
end;
$$;

-- Solo usuarios con sesión pueden llamar a estas funciones (y ellas validan el resto).
revoke execute on function public.require_active_user() from public, anon, authenticated;
revoke execute on function public.adjust_inventory(uuid, public.movement_type, integer, text) from public, anon;
revoke execute on function public.create_sale(uuid, jsonb, text, text, timestamptz, numeric, numeric, text, text, uuid) from public, anon;
revoke execute on function public.refund_sale(uuid, text) from public, anon;
revoke execute on function public.close_month(integer, integer, uuid) from public, anon;

grant execute on function public.adjust_inventory(uuid, public.movement_type, integer, text) to authenticated;
grant execute on function public.create_sale(uuid, jsonb, text, text, timestamptz, numeric, numeric, text, text, uuid) to authenticated;
grant execute on function public.refund_sale(uuid, text) to authenticated;
grant execute on function public.close_month(integer, integer, uuid) to authenticated;
