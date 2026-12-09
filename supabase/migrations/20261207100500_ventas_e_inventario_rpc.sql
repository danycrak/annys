-- =============================================================================
-- ANNYS · Correcciones P01, P02 y P03 · Ventas e inventario transaccionales
-- Funciones: adjust_inventory(), create_sale(), return_sale().
-- Se quitan los permisos directos que permitían falsear ventas o el detalle.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Entrada, salida o ajuste de inventario.
--   entry      : suma p_quantity
--   exit       : resta p_quantity (nunca deja stock negativo)
--   adjustment : p_quantity es el stock contado (conteo físico); se guarda la diferencia
-- -----------------------------------------------------------------------------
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

  update public.products set stock = v_new where id = v_product.id;

  insert into public.inventory_movements
    (product_id, seller_id, movement_type, quantity, previous_stock, new_stock, description)
  values
    (v_product.id, v_product.seller_id, p_movement_type, v_qty, v_product.stock, v_new, p_description)
  returning * into v_mov;

  return v_mov;
end;
$$;

revoke execute on function public.adjust_inventory(uuid, text, integer, text) from public, anon;
grant execute on function public.adjust_inventory(uuid, text, integer, text) to authenticated;

-- -----------------------------------------------------------------------------
-- Registrar una venta completa en una sola transacción.
-- p_items: [{"product_id": "...", "quantity": 2}, ...]
-- Precio y costo se copian del producto en ese momento (historial intacto).
-- p_client_request_id: UUID que genera la app; si se repite, devuelve la misma venta.
-- p_seller_id: solo el admin puede registrar a nombre de otro vendedor.
-- -----------------------------------------------------------------------------
create or replace function public.create_sale(
  p_client_request_id uuid,
  p_items jsonb,
  p_customer_name text default null,
  p_customer_phone text default null,
  p_sale_date timestamptz default now(),
  p_discount numeric default 0,
  p_amount_paid numeric default 0,
  p_payment_method text default null,
  p_notes text default null,
  p_seller_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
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
       nullif(trim(p_payment_method), ''), 'completed', p_notes, p_client_request_id)
    returning * into v_sale;
  exception when unique_violation then
    -- Otro intento simultáneo con el mismo client_request_id ganó la carrera.
    select * into v_existing from public.sales
    where seller_id = v_seller and client_request_id = p_client_request_id;
    return jsonb_build_object('sale_id', v_existing.id, 'sale_number', v_existing.sale_number,
                              'total', v_existing.total, 'duplicated', true);
  end;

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
$$;

revoke execute on function public.create_sale(uuid, jsonb, text, text, timestamptz, numeric, numeric, text, text, uuid) from public, anon;
grant execute on function public.create_sale(uuid, jsonb, text, text, timestamptz, numeric, numeric, text, text, uuid) to authenticated;

-- -----------------------------------------------------------------------------
-- Devolver o anular una venta: repone el stock con movimientos 'return'.
-- La venta y su detalle se conservan (solo cambia sale_status).
-- -----------------------------------------------------------------------------
create or replace function public.return_sale(
  p_sale_id uuid,
  p_reason text default null,
  p_new_status text default 'returned'
)
returns public.sales
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_sale public.sales;
begin
  if v_uid is null or not public.is_active_user() then
    raise exception 'Debes iniciar sesión con un usuario activo' using errcode = '42501';
  end if;
  if p_new_status not in ('returned', 'cancelled') then
    raise exception 'Estado no válido: usa returned o cancelled';
  end if;

  select * into v_sale from public.sales where id = p_sale_id for update;
  if not found then
    raise exception 'La venta no existe';
  end if;
  if v_sale.seller_id <> v_uid and not public.is_admin() then
    raise exception 'No puedes modificar ventas de otro vendedor' using errcode = '42501';
  end if;
  if v_sale.sale_status <> 'completed' then
    raise exception 'La venta ya está %', v_sale.sale_status;
  end if;
  if public.is_period_closed(v_sale.seller_id, (v_sale.sale_date at time zone 'America/Guayaquil')::date) then
    raise exception 'El mes de esta venta está cerrado' using errcode = '42501';
  end if;

  perform 1 from public.products p
  where p.id in (select product_id from public.sale_items where sale_id = v_sale.id)
  order by p.id
  for update;

  insert into public.inventory_movements
    (product_id, seller_id, movement_type, quantity, previous_stock, new_stock, description, reference_id)
  select p.id, p.seller_id, 'return', i.qty, p.stock, p.stock + i.qty,
         coalesce(p_reason, case p_new_status when 'returned' then 'Devolución' else 'Anulación' end)
           || ' de ' || v_sale.sale_number,
         v_sale.id
  from (select product_id, sum(quantity) as qty from public.sale_items
        where sale_id = v_sale.id group by product_id) i
  join public.products p on p.id = i.product_id;

  update public.products p set stock = p.stock + i.qty
  from (select product_id, sum(quantity) as qty from public.sale_items
        where sale_id = v_sale.id group by product_id) i
  where p.id = i.product_id;

  update public.sales
  set sale_status = p_new_status,
      notes = concat_ws(E'\n', notes,
                        '[' || p_new_status || ' ' || to_char(now() at time zone 'America/Guayaquil', 'YYYY-MM-DD HH24:MI') || '] '
                        || coalesce(p_reason, ''))
  where id = v_sale.id
  returning * into v_sale;

  return v_sale;
end;
$$;

revoke execute on function public.return_sale(uuid, text, text) from public, anon;
grant execute on function public.return_sale(uuid, text, text) to authenticated;

-- -----------------------------------------------------------------------------
-- P03 · Permisos directos: ventas y detalle solo nacen de create_sale().
-- -----------------------------------------------------------------------------
revoke insert, update, delete on public.sale_items from authenticated;
revoke insert, update, delete on public.sales from authenticated;
grant update (customer_name, customer_phone, payment_method, notes, amount_paid) on public.sales to authenticated;

-- Al editar una venta: el estado de pago se recalcula y no se toca un mes cerrado.
create or replace function public.guard_sales_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.is_period_closed(old.seller_id, (old.sale_date at time zone 'America/Guayaquil')::date) then
    raise exception 'El mes de esta venta está cerrado; no se puede modificar' using errcode = '42501';
  end if;
  new.payment_status := case when new.amount_paid >= new.total then 'paid'
                             when new.amount_paid > 0 then 'partial'
                             else 'pending' end;
  return new;
end;
$$;

revoke execute on function public.guard_sales_update() from public, anon, authenticated;

drop trigger if exists sales_guard_update on public.sales;
create trigger sales_guard_update
  before update on public.sales
  for each row execute function public.guard_sales_update();
