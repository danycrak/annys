-- =============================================================================
-- ANNYS · Fase 2 · APLICAR CORRECCIONES EN PRODUCCIÓN (todo junto)
-- =============================================================================
-- Qué es: las 9 migraciones incrementales de supabase/migrations/
--   (20261207100000 … 20261207100800) y el paso A de seed.sql, en un solo
--   archivo para pegar en Supabase → SQL Editor → Run.
-- · No borra tablas, columnas, datos ni usuarios. No cambia roles ni contraseñas.
-- · Es idempotente: si se ejecuta dos veces no duplica nada.
-- · Va dentro de BEGIN … COMMIT: si algo falla, no se aplica NADA.
-- · NO incluye la línea base (20261207090000): esa ya existe en tu base.
-- Después: ejecuta supabase/tests/01_pruebas_fase2.sql para comprobarlo.
-- =============================================================================

begin;


-- >>>>>>>>>> 20261207100000_updated_at.sql
-- =============================================================================
-- ANNYS · Corrección P12 · Mantener updated_at
-- Incremental e idempotente. No modifica datos.
-- =============================================================================

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

revoke execute on function public.set_updated_at() from public, anon, authenticated;

do $$
declare
  t text;
begin
  foreach t in array array['profiles', 'categories', 'products', 'sales', 'expenses'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_set_updated_at', t);
    execute format('create trigger %I before update on public.%I for each row execute function public.set_updated_at()',
                   t || '_set_updated_at', t);
  end loop;
end;
$$;

-- >>>>>>>>>> 20261207100100_usuarios_activos_y_perfiles.sql
-- =============================================================================
-- ANNYS · Correcciones P07 y P11 · Usuarios activos y perfiles automáticos
-- Incremental e idempotente. No cambia roles ni datos de Daniel, Any y Even.
-- =============================================================================

-- P07 · current_user_role(): misma firma y permisos; solo añade "perfil activo".
-- Así un admin desactivado deja de ser admin (is_admin() usa esta función).
create or replace function public.current_user_role()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select p.role
  from public.profiles as p
  where p.id = (select auth.uid())
    and p.active
  limit 1;
$$;

-- Usuario autenticado con perfil activo (admin o seller).
create or replace function public.is_active_user()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.current_user_role() is not null;
$$;

revoke execute on function public.is_active_user() from public;
grant execute on function public.is_active_user() to anon, authenticated;

-- P07 · Política RESTRICTIVA: se SUMA a las existentes (no las reemplaza).
-- Para cualquier operación de un usuario autenticado exige perfil activo.
-- No se aplica a profiles (para que la app pueda mostrar "cuenta inactiva") ni a categories.
do $$
declare
  t text;
begin
  foreach t in array array['products', 'product_images', 'inventory_movements', 'sales', 'sale_items',
                           'expenses', 'monthly_closings', 'ai_insights'] loop
    execute format('drop policy if exists %I on public.%I', t || '_require_active_user', t);
    execute format(
      'create policy %I on public.%I as restrictive for all to authenticated
         using ((select public.is_active_user())) with check ((select public.is_active_user()))',
      t || '_require_active_user', t);
  end loop;
end;
$$;

-- P11 · Usuarios nuevos: nacen inactivos (los tres perfiles actuales no cambian).
alter table public.profiles alter column active set default false;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, email, full_name, role, active)
  values (
    new.id,
    coalesce(new.email, new.id::text || '@sin-correo.local'),
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''), split_part(coalesce(new.email, 'usuario'), '@', 1)),
    'seller',   -- nunca se toma el rol de los metadatos
    false       -- el administrador lo activa
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

revoke execute on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- El admin podrá activar vendedores y cambiar roles desde la app (fase 3).
-- Un trigger impide que alguien que no es admin cambie role, active o email.
grant update (role, active) on public.profiles to authenticated;

create or replace function public.protect_profile_fields()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- auth.uid() nulo = SQL Editor o backend con service_role.
  if (select auth.uid()) is not null and not public.is_admin() then
    if new.role is distinct from old.role
       or new.active is distinct from old.active
       or new.email is distinct from old.email
       or new.id is distinct from old.id then
      raise exception 'No tienes permiso para cambiar el rol, el estado o el correo del perfil'
        using errcode = '42501';
    end if;
  end if;

  -- Siempre debe quedar al menos un administrador activo.
  if old.role = 'admin' and old.active
     and (new.role <> 'admin' or not new.active)
     and not exists (select 1 from public.profiles
                     where role = 'admin' and active and id <> old.id) then
    raise exception 'Debe existir al menos un administrador activo';
  end if;

  return new;
end;
$$;

revoke execute on function public.protect_profile_fields() from public, anon, authenticated;

drop trigger if exists profiles_protect_fields on public.profiles;
create trigger profiles_protect_fields
  before update on public.profiles
  for each row execute function public.protect_profile_fields();

-- >>>>>>>>>> 20261207100200_ventas_idempotencia_y_numero.sql
-- =============================================================================
-- ANNYS · Corrección P04 · Número de venta e idempotencia
-- Añade 2 columnas a sales (tabla vacía en la auditoría). No renombra nada.
-- =============================================================================

create sequence if not exists public.sales_number_seq;

alter table public.sales
  add column if not exists sale_number text
    default ('V-' || lpad(nextval('public.sales_number_seq')::text, 6, '0')),
  add column if not exists client_request_id uuid;

comment on column public.sales.sale_number is 'Número legible de la venta (V-000001).';
comment on column public.sales.client_request_id is 'UUID que genera la app por cada venta; evita duplicados si se reintenta.';

create unique index if not exists sales_sale_number_key on public.sales (sale_number);
create unique index if not exists sales_seller_request_key
  on public.sales (seller_id, client_request_id) where client_request_id is not null;

-- Monto pagado nunca mayor que el total.
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'sales_amount_paid_le_total'
                   and conrelid = 'public.sales'::regclass) then
    alter table public.sales add constraint sales_amount_paid_le_total check (amount_paid <= total);
  end if;
end;
$$;

-- La secuencia solo la usa create_sale() (que corre con permisos del propietario).
revoke all on sequence public.sales_number_seq from public, anon, authenticated;

-- >>>>>>>>>> 20261207100300_integridad_inventario_e_imagenes.sql
-- =============================================================================
-- ANNYS · Correcciones P02 (parte), P15 y P16 · Integridad de inventario e imágenes
-- Incremental e idempotente. Las tablas afectadas estaban vacías en la auditoría.
-- =============================================================================

-- P15 · El movimiento debe cuadrar: stock nuevo = anterior ± cantidad según el tipo.
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'inventory_movements_stock_math_check'
                   and conrelid = 'public.inventory_movements'::regclass) then
    alter table public.inventory_movements add constraint inventory_movements_stock_math_check check (
      (movement_type in ('entry', 'return') and new_stock = previous_stock + quantity)
      or (movement_type in ('exit', 'sale') and new_stock = previous_stock - quantity)
      or (movement_type = 'adjustment' and abs(new_stock - previous_stock) = quantity)
    );
  end if;
end;
$$;

-- P16 · Una sola foto principal por producto y rutas de archivo únicas.
create unique index if not exists product_images_one_primary_idx
  on public.product_images (product_id) where is_primary;
create unique index if not exists product_images_storage_path_key
  on public.product_images (storage_path);

-- P02 · El stock y el dueño del producto ya no se editan directamente.
-- Antes: UPDATE en toda la tabla. Ahora: UPDATE solo en columnas editables.
-- El stock cambia únicamente con adjust_inventory(), create_sale() y return_sale().
revoke update on public.products from authenticated;
grant update (category_id, name, description, cost_price, sale_price, minimum_stock, active, featured)
  on public.products to authenticated;

-- Stock inicial al crear un producto: queda registrado como movimiento de entrada.
create or replace function public.log_initial_stock()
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
      (new.id, new.seller_id, 'entry', new.stock, 0, new.stock, 'Stock inicial al crear el producto');
  end if;
  return new;
end;
$$;

revoke execute on function public.log_initial_stock() from public, anon, authenticated;

drop trigger if exists products_log_initial_stock on public.products;
create trigger products_log_initial_stock
  after insert on public.products
  for each row execute function public.log_initial_stock();

-- >>>>>>>>>> 20261207100400_cierre_mensual.sql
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

-- >>>>>>>>>> 20261207100500_ventas_e_inventario_rpc.sql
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

-- >>>>>>>>>> 20261207100600_auditoria.sql
-- =============================================================================
-- ANNYS · Corrección P13 · Bitácora de auditoría
-- Escribe en audit_logs con sus columnas reales (action, entity_type, entity_id,
-- old_data, new_data, user_id, ip_address). Nadie puede editarla ni borrarla
-- desde la app; solo el administrador la lee.
-- =============================================================================

create or replace function public.audit_row_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_user uuid;
  v_ip inet;
  v_old jsonb;
  v_new jsonb;
  v_raw text;
begin
  if tg_op in ('UPDATE', 'DELETE') then v_old := to_jsonb(old); end if;
  if tg_op in ('INSERT', 'UPDATE') then v_new := to_jsonb(new); end if;

  -- Una actualización que solo cambia updated_at no se registra.
  if tg_op = 'UPDATE' and (v_old - 'updated_at') = (v_new - 'updated_at') then
    return new;
  end if;

  -- user_id tiene clave foránea a profiles: solo se guarda si el perfil existe.
  if v_uid is not null and exists (select 1 from public.profiles where id = v_uid) then
    v_user := v_uid;
  end if;

  -- IP del cliente (PostgREST expone las cabeceras). Si no es válida, queda vacía.
  begin
    v_raw := trim(split_part(coalesce(
      current_setting('request.headers', true)::json ->> 'x-forwarded-for',
      current_setting('request.headers', true)::json ->> 'x-real-ip', ''), ',', 1));
    if v_raw <> '' then
      v_ip := v_raw::inet;
    end if;
  exception when others then
    v_ip := null;
  end;

  insert into public.audit_logs (user_id, action, entity_type, entity_id, old_data, new_data, ip_address)
  values (v_user, lower(tg_op), tg_table_name, coalesce((v_new ->> 'id'), (v_old ->> 'id'))::uuid, v_old, v_new, v_ip);

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

revoke execute on function public.audit_row_change() from public, anon, authenticated;

do $$
declare
  t text;
begin
  foreach t in array array['profiles', 'categories', 'products', 'product_images', 'sales',
                           'expenses', 'monthly_closings'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_audit', t);
    execute format('create trigger %I after insert or update or delete on public.%I
                    for each row execute function public.audit_row_change()', t || '_audit', t);
  end loop;
end;
$$;

-- Solo el administrador (activo) lee la bitácora. Sin INSERT/UPDATE/DELETE para la app.
drop policy if exists audit_logs_admin_read on public.audit_logs;
create policy audit_logs_admin_read on public.audit_logs
  as permissive for select to authenticated
  using ((select public.is_admin()));

revoke all on public.audit_logs from anon, authenticated;
grant select on public.audit_logs to authenticated;

-- >>>>>>>>>> 20261207100700_catalogo_publico.sql
-- =============================================================================
-- ANNYS · Correcciones P08, P09 y P10 · Catálogo público y contactos
-- Las vistas se ejecutan con permisos del propietario (intencional): así muestran
-- solo columnas públicas a cualquiera, con o sin sesión, sin abrir las tablas.
-- =============================================================================

-- Productos publicados: activos, de vendedores activos y de categorías activas
-- (o sin categoría). Nunca expone cost_price ni el stock exacto.
create or replace view public.catalog_products with (security_barrier = true) as
select
  p.id,
  p.name,
  p.description,
  p.sale_price,
  p.featured,
  (p.stock > 0) as in_stock,
  p.category_id,
  c.name as category_name,
  p.seller_id,
  s.full_name as seller_name,
  s.whatsapp_number as seller_whatsapp,
  (select pi.storage_path from public.product_images pi
    where pi.product_id = p.id
    order by pi.is_primary desc, pi.sort_order, pi.created_at
    limit 1) as primary_image_path,
  p.created_at,
  p.updated_at
from public.products p
join public.profiles s on s.id = p.seller_id and s.active
left join public.categories c on c.id = p.category_id
where p.active
  and (p.category_id is null or c.active);

comment on view public.catalog_products is
  'Catálogo público: solo columnas públicas; in_stock en lugar del stock exacto.';

create or replace view public.catalog_product_images with (security_barrier = true) as
select pi.id, pi.product_id, pi.storage_path, pi.is_primary, pi.sort_order
from public.product_images pi
where exists (select 1 from public.catalog_products cp where cp.id = pi.product_id);

-- P10 · Mismo nombre y mismas columnas; ahora incluye al admin que también vende.
create or replace view public.public_seller_contacts with (security_barrier = true) as
select id, full_name, whatsapp_number
from public.profiles
where active = true and role in ('seller', 'admin');

revoke all on public.catalog_products, public.catalog_product_images, public.public_seller_contacts
  from public, anon, authenticated;
grant select on public.catalog_products, public.catalog_product_images, public.public_seller_contacts
  to anon, authenticated;

-- >>>>>>>>>> 20261207100800_storage_imagenes.sql
-- =============================================================================
-- ANNYS · Corrección P05 · Bucket product-images y sus políticas
-- Ruta obligatoria de cada archivo: {seller_id}/{product_id}/{nombre}.{jpg|png|webp}
-- =============================================================================

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-images', 'product-images', true, 5242880,
        array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

-- ¿El usuario actual puede gestionar el archivo con esta ruta?
create or replace function public.can_manage_product_image(p_name text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_seller text := split_part(coalesce(p_name, ''), '/', 1);
  v_product text := split_part(coalesce(p_name, ''), '/', 2);
  v_uuid constant text := '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$';
begin
  if (select auth.uid()) is null or not public.is_active_user() then
    return false;
  end if;
  if v_seller !~ v_uuid or v_product !~ v_uuid or split_part(p_name, '/', 3) = '' then
    return false;
  end if;
  return exists (
    select 1 from public.products p
    where p.id = v_product::uuid
      and p.seller_id = v_seller::uuid
      and (p.seller_id = (select auth.uid()) or public.is_admin())
  );
end;
$$;

revoke execute on function public.can_manage_product_image(text) from public, anon;
grant execute on function public.can_manage_product_image(text) to authenticated;

drop policy if exists product_images_storage_select on storage.objects;
create policy product_images_storage_select on storage.objects
  for select to authenticated
  using (bucket_id = 'product-images' and public.can_manage_product_image(name));

drop policy if exists product_images_storage_insert on storage.objects;
create policy product_images_storage_insert on storage.objects
  for insert to authenticated
  with check (bucket_id = 'product-images' and public.can_manage_product_image(name));

drop policy if exists product_images_storage_update on storage.objects;
create policy product_images_storage_update on storage.objects
  for update to authenticated
  using (bucket_id = 'product-images' and public.can_manage_product_image(name))
  with check (bucket_id = 'product-images' and public.can_manage_product_image(name));

drop policy if exists product_images_storage_delete on storage.objects;
create policy product_images_storage_delete on storage.objects
  for delete to authenticated
  using (bucket_id = 'product-images' and public.can_manage_product_image(name));

-- >>>>>>>>>> seed.sql (paso A: categorías)
-- PASO A · Categorías iniciales (P06). Solo se insertan si no existen
-- (la base tiene un índice único sobre lower(name)).
insert into public.categories (name, description, icon)
select v.name, v.description, v.icon
from (values
  ('Tecnología',          'Electrónica, accesorios tecnológicos y gadgets.', 'cpu'),
  ('Bolsos y accesorios', 'Bolsos, mochilas, carteras y accesorios.',        'shopping-bag'),
  ('Joyería',             'Joyería y bisutería.',                             'gem')
) as v(name, description, icon)
where not exists (select 1 from public.categories c where lower(c.name) = lower(v.name));

commit;

-- Comprobación rápida (debe devolver 3 categorías y el bucket):
select (select count(*) from public.categories) as categorias,
       (select count(*) from storage.buckets where id = 'product-images') as bucket_product_images;
