-- =============================================================================
-- ANNYS · Pruebas de base de datos, RLS, Storage y reglas de negocio
-- =============================================================================
-- Cómo usarlo: pega TODO este archivo en Supabase → SQL Editor → Run.
-- · Crea usuarios y datos de prueba FICTICIOS y, al terminar, los deshace
--   (subtransacción revertida): no deja ningún dato en tu base.
-- · El resultado es una tabla: la fila 0 es el resumen; luego cada prueba con
--   ok = true / false (las que fallan aparecen primero).
-- · Simula a cada usuario con "set local role" y el JWT, igual que hace la API.
-- · Requiere haber ejecutado antes las migraciones y supabase/seed.sql (paso A).
-- =============================================================================

create temp table resultados (
  n serial, prueba text, ok boolean, detalle text
);
grant all on resultados to public;
grant all on sequence resultados_n_seq to public;

create function pg_temp.check(p_prueba text, p_ok boolean, p_detalle text default null)
returns void language sql as $$
  insert into pg_temp.resultados (prueba, ok, detalle) values (p_prueba, coalesce(p_ok, false), p_detalle);
$$;

-- Ejecuta SQL y devuelve el error (o null si no hubo error).
create function pg_temp.error_de(p_sql text)
returns text language plpgsql as $$
begin
  execute p_sql;
  return null;
exception when others then
  return sqlstate || ': ' || sqlerrm;
end;
$$;

create function pg_temp.como(p_user uuid)
returns void language plpgsql as $$
begin
  if p_user is null then
    perform set_config('request.jwt.claims', '{"role":"anon"}', true);
    perform set_config('request.jwt.claim.sub', '', true);
    execute 'set local role anon';
  else
    perform set_config('request.jwt.claims',
      json_build_object('sub', p_user, 'role', 'authenticated')::text, true);
    perform set_config('request.jwt.claim.sub', p_user::text, true);
    execute 'set local role authenticated';
  end if;
end;
$$;

grant execute on function pg_temp.check(text, boolean, text), pg_temp.error_de(text), pg_temp.como(uuid) to public;


-- ---------------------------------------------------------------------------
-- Ejecutor: corre todas las pruebas y después revierte sus cambios.
-- ---------------------------------------------------------------------------
create function pg_temp.ejecutar_pruebas()
returns table (n integer, prueba text, ok boolean, detalle text)
language plpgsql as $ejecutor$
declare
  v_resultados jsonb;
begin
  begin
    execute $pruebas$
-- Ids fijos de los usuarios ficticios
create temp table t (k text primary key, v text) on commit drop;
grant all on t to public;
insert into t values
  ('admin',   '00000000-0000-4000-a000-00000000000a'),
  ('any',     '00000000-0000-4000-a000-00000000000b'),
  ('even',    '00000000-0000-4000-a000-00000000000c'),
  ('inactivo','00000000-0000-4000-a000-00000000000d');

create function pg_temp.id(p_k text) returns uuid language sql stable as $$
  select v::uuid from pg_temp.t where k = p_k
$$;
grant execute on function pg_temp.id(text) to public;

-- ---------------------------------------------------------------------------
-- 1–7. Estructura (como postgres)
-- ---------------------------------------------------------------------------
select pg_temp.check('01 Existen las 11 tablas',
  (select count(*) from information_schema.tables where table_schema = 'public' and table_type = 'BASE TABLE'
     and table_name in ('profiles','categories','products','product_images','inventory_movements','sales',
                        'sale_items','expenses','monthly_closings','ai_insights','audit_logs')) = 11);

select pg_temp.check('02 Claves foráneas definidas (>= 15)',
  (select count(*) from information_schema.table_constraints
    where table_schema = 'public' and constraint_type = 'FOREIGN KEY') >= 15,
  (select count(*) from information_schema.table_constraints
    where table_schema = 'public' and constraint_type = 'FOREIGN KEY')::text || ' FKs');

select pg_temp.check('03 Restricciones CHECK activas (>= 30)',
  (select count(*) from pg_constraint c join pg_namespace n on n.oid = c.connamespace
    where n.nspname = 'public' and c.contype = 'c') >= 30,
  (select count(*) from pg_constraint c join pg_namespace n on n.oid = c.connamespace
    where n.nspname = 'public' and c.contype = 'c')::text || ' CHECKs');

select pg_temp.check('04 RLS habilitado en las 11 tablas',
  (select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r' and c.relrowsecurity) = 11);

select pg_temp.check('05 Cada tabla tiene al menos una política',
  not exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
               where n.nspname = 'public' and c.relkind = 'r'
                 and not exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname)),
  (select count(*) from pg_policies where schemaname = 'public')::text || ' políticas');

select pg_temp.check('06 Categorías iniciales (seed.sql)',
  (select count(*) from public.categories where slug in ('tecnologia','bolsos-y-accesorios','joyeria')) = 3,
  'Si falla: ejecuta supabase/seed.sql (paso A)');

select pg_temp.check('07 Bucket product-images público con límite y tipos',
  exists (select 1 from storage.buckets where id = 'product-images' and public
            and file_size_limit = 5242880 and allowed_mime_types @> array['image/webp']));

select pg_temp.check('07b Políticas de Storage para product-images (4)',
  (select count(*) from pg_policies where schemaname = 'storage' and tablename = 'objects'
     and policyname like 'product_images_%') = 4);

-- ---------------------------------------------------------------------------
-- Datos de prueba (como postgres)
-- ---------------------------------------------------------------------------
insert into auth.users (id, email, aud, role)
select pg_temp.id(k), k || '@prueba.annys.local', 'authenticated', 'authenticated'
from pg_temp.t;

select pg_temp.check('08 Trigger crea perfil inactivo y vendedor al crear usuario',
  (select count(*) from public.profiles
    where id in (select v::uuid from pg_temp.t) and role = 'seller' and not active) = 4);

update public.profiles set role = 'admin', active = true, full_name = 'Admin prueba' where id = pg_temp.id('admin');
update public.profiles set active = true, full_name = 'Any prueba', whatsapp_number = '593900000001' where id = pg_temp.id('any');
update public.profiles set active = true, full_name = 'Even prueba', whatsapp_number = '593900000002' where id = pg_temp.id('even');

insert into public.categories (name, slug) values ('Categoría prueba', 'categoria-prueba-annys');
insert into public.categories (name, slug, active) values ('Categoría inactiva prueba', 'categoria-inactiva-annys', false);

-- ---------------------------------------------------------------------------
-- Vendedora Any
-- ---------------------------------------------------------------------------
select pg_temp.como(pg_temp.id('any'));

insert into public.products (seller_id, category_id, name, cost_price, sale_price, stock, minimum_stock)
values (pg_temp.id('even'),  -- intenta crear el producto a nombre de Even
        (select id from public.categories where slug = 'categoria-prueba-annys'),
        'Cartera prueba Any', 10, 25, 10, 2);

select pg_temp.check('09 Vendedor no puede asignar un producto a otro vendedor (seller_id forzado)',
  (select seller_id from public.products where name = 'Cartera prueba Any') = pg_temp.id('any'));

select pg_temp.check('10 El stock inicial queda registrado como movimiento',
  (select count(*) from public.inventory_movements m join public.products p on p.id = m.product_id
    where p.name = 'Cartera prueba Any' and m.movement_type = 'in' and m.quantity = 10) = 1);

reset role;
select pg_temp.como(pg_temp.id('even'));
insert into public.products (category_id, name, cost_price, sale_price, stock)
values ((select id from public.categories where slug = 'categoria-prueba-annys'), 'Collar prueba Even', 4, 12, 5);
insert into public.expenses (description, amount) values ('Empaques Even prueba', 7.5);

reset role;
insert into t values
  ('p_any',  (select id::text from public.products where name = 'Cartera prueba Any')),
  ('p_even', (select id::text from public.products where name = 'Collar prueba Even'));

-- ---------------------------------------------------------------------------
-- 11–22. Aislamiento entre vendedores (Any intenta ver/tocar lo de Even)
-- ---------------------------------------------------------------------------
select pg_temp.como(pg_temp.id('any'));

select pg_temp.check('11 Any no ve productos (ni costos) de Even',
  (select count(*) from public.products where seller_id = pg_temp.id('even')) = 0
  and (select count(*) from public.products) >= 1);

with u as (update public.products set sale_price = 1 where id = pg_temp.id('p_even') returning 1)
select pg_temp.check('12 Any no puede editar productos de Even', (select count(*) from u) = 0);

with d as (delete from public.products where id = pg_temp.id('p_even') returning 1)
select pg_temp.check('13 Any no puede borrar productos de Even', (select count(*) from d) = 0);

select pg_temp.check('14 Any solo ve su propio perfil', (select count(*) from public.profiles) = 1);

select pg_temp.check('15 Any no puede hacerse administradora',
  pg_temp.error_de($$update public.profiles set role = 'admin' where id = auth.uid()$$) is not null,
  pg_temp.error_de($$update public.profiles set role = 'admin' where id = auth.uid()$$));

select pg_temp.check('16 Any no puede cambiar su estado activo',
  pg_temp.error_de($$update public.profiles set active = false where id = auth.uid()$$) is not null);

select pg_temp.check('17 Any sí puede editar su WhatsApp',
  pg_temp.error_de($$update public.profiles set whatsapp_number = '593911111111' where id = auth.uid()$$) is null);

select pg_temp.check('18 Any no puede cambiar el stock directamente',
  pg_temp.error_de(format($$update public.products set stock = 999 where id = %L$$, pg_temp.id('p_any'))) is not null);

select pg_temp.check('19 Any no puede insertar movimientos de inventario a mano',
  pg_temp.error_de(format($$insert into public.inventory_movements (product_id, seller_id, movement_type, quantity, previous_stock, new_stock)
                           values (%L, %L, 'in', 5, 10, 15)$$, pg_temp.id('p_any'), pg_temp.id('any'))) is not null);

select pg_temp.check('20 Any no puede ajustar inventario de Even',
  pg_temp.error_de(format($$select public.adjust_inventory(%L, 'in', 5, 'x')$$, pg_temp.id('p_even'))) is not null);

select pg_temp.check('21 Any no ve gastos de Even', (select count(*) from public.expenses) = 0);

select pg_temp.check('22 Any no puede vender productos de Even',
  pg_temp.error_de(format($$select public.create_sale(gen_random_uuid(), '[{"product_id":"%s","quantity":1}]'::jsonb)$$,
                   pg_temp.id('p_even'))) is not null);

-- ---------------------------------------------------------------------------
-- 23–35. Inventario y ventas de Any
-- ---------------------------------------------------------------------------
select pg_temp.check('23 Entrada de inventario suma stock y registra movimiento',
  (select (public.adjust_inventory(pg_temp.id('p_any'), 'in', 5, 'Compra proveedor')).new_stock) = 15);

select pg_temp.check('24 Salida mayor al stock se rechaza (stock nunca negativo)',
  pg_temp.error_de(format($$select public.adjust_inventory(%L, 'out', 100, 'Merma')$$, pg_temp.id('p_any'))) is not null
  and (select stock from public.products where id = pg_temp.id('p_any')) = 15);

insert into pg_temp.t values ('req1', gen_random_uuid()::text);

insert into pg_temp.t values ('venta1_total', (select (public.create_sale(pg_temp.id('req1'),
            format('[{"product_id":"%s","quantity":3}]', pg_temp.id('p_any'))::jsonb,
            'Cliente prueba', null, now(), 5, 0, 'cash')).total::text));
select pg_temp.check('25 Venta registra cabecera, detalle y descuenta stock',
  (select v from pg_temp.t where k = 'venta1_total')::numeric = 70
  and (select count(*) from public.sale_items i join public.sales s on s.id = i.sale_id
        where s.client_request_id = pg_temp.id('req1')) = 1
  and (select stock from public.products where id = pg_temp.id('p_any')) = 12,
  'total esperado 3 x 25 - 5 de descuento = 70; stock 15 -> 12');

select pg_temp.check('26 Reintento con el mismo client_request_id no duplica la venta',
  (select (public.create_sale(pg_temp.id('req1'),
            format('[{"product_id":"%s","quantity":3}]', pg_temp.id('p_any'))::jsonb)).id)
    = (select id from public.sales where client_request_id = pg_temp.id('req1'))
  and (select count(*) from public.sales where client_request_id = pg_temp.id('req1')) = 1
  and (select stock from public.products where id = pg_temp.id('p_any')) = 12);

select pg_temp.check('27 Venta con stock insuficiente se rechaza completa',
  pg_temp.error_de(format($$select public.create_sale(gen_random_uuid(), '[{"product_id":"%s","quantity":50}]'::jsonb)$$,
                   pg_temp.id('p_any'))) is not null
  and (select stock from public.products where id = pg_temp.id('p_any')) = 12);

select pg_temp.check('28 Movimiento de venta enlazado a la venta',
  exists (select 1 from public.inventory_movements m join public.sales s on s.id = m.reference_id
           where s.client_request_id = pg_temp.id('req1') and m.movement_type = 'sale'
             and m.quantity = -3 and m.previous_stock = 15 and m.new_stock = 12));

update public.products set cost_price = 99 where id = pg_temp.id('p_any');
select pg_temp.check('29 Cambiar el costo después no altera el costo histórico de la venta',
  (select i.unit_cost_price from public.sale_items i join public.sales s on s.id = i.sale_id
    where s.client_request_id = pg_temp.id('req1')) = 10);

select pg_temp.check('30 No se puede cambiar el total de una venta',
  pg_temp.error_de($$update public.sales set total = 1$$) is not null);

update public.sales set amount_paid = 70 where client_request_id = pg_temp.id('req1');
select pg_temp.check('31 Registrar el pago completo marca la venta como pagada',
  (select payment_status from public.sales where client_request_id = pg_temp.id('req1')) = 'paid');

select pg_temp.check('32 No se pueden borrar ventas',
  pg_temp.error_de($$delete from public.sales$$) is not null);

insert into pg_temp.t values ('dev1', (select (public.refund_sale((select id from public.sales
   where client_request_id = pg_temp.id('req1')), 'Talla equivocada')).payment_status::text));
select pg_temp.check('33 Devolución repone stock y marca la venta como devuelta',
  (select v from pg_temp.t where k = 'dev1') = 'refunded'
  and (select stock from public.products where id = pg_temp.id('p_any')) = 15
  and exists (select 1 from public.inventory_movements where movement_type = 'return' and quantity = 3
                and product_id = pg_temp.id('p_any')));

select pg_temp.check('34 Una venta no se puede devolver dos veces',
  pg_temp.error_de(format($$select public.refund_sale(%L, 'otra vez')$$,
                   (select id from public.sales where client_request_id = pg_temp.id('req1')))) is not null);

select pg_temp.check('35 Producto con ventas no se puede borrar',
  pg_temp.error_de(format($$delete from public.products where id = %L$$, pg_temp.id('p_any'))) is not null);

select pg_temp.check('36 Any no puede crear categorías',
  pg_temp.error_de($$insert into public.categories (name) values ('Hackeo')$$) is not null);

select pg_temp.check('37 Any no puede leer la auditoría', (select count(*) from public.audit_logs) = 0);

select pg_temp.check('38 Any no puede cerrar el mes de Even',
  pg_temp.error_de(format($$select public.close_month(2025, 1, %L)$$, pg_temp.id('even'))) is not null);

select pg_temp.check('39 No se puede cerrar el mes en curso',
  pg_temp.error_de(format($$select public.close_month(%s, %s)$$,
     extract(year from now() at time zone 'America/Guayaquil')::int,
     extract(month from now() at time zone 'America/Guayaquil')::int)) is not null);

-- Venta y gasto en el mes anterior, luego cierre de ese mes
insert into pg_temp.t values ('mes_ant', (date_trunc('month', now() at time zone 'America/Guayaquil') - interval '10 days')::text);
select public.create_sale(gen_random_uuid(),
  format('[{"product_id":"%s","quantity":2,"unit_sale_price":20}]', pg_temp.id('p_any'))::jsonb,
  null, null, (select v::timestamp from pg_temp.t where k = 'mes_ant') at time zone 'America/Guayaquil', 0, 10);
insert into public.expenses (description, amount, expense_date)
values ('Publicidad prueba', 6, (select v::date from pg_temp.t where k = 'mes_ant'));

select pg_temp.check('40 Cierre mensual calcula ventas, costo, gastos y utilidad',
  (select row(c.total_sales, c.total_units_sold, c.total_cost, c.gross_profit, c.total_expenses, c.net_profit, c.pending_payments)::text
     from public.close_month(extract(year from (select v::date from pg_temp.t where k = 'mes_ant'))::int,
                             extract(month from (select v::date from pg_temp.t where k = 'mes_ant'))::int) c)
  = '(40.00,2,198.00,-158.00,6.00,-164.00,30.00)',
  'esperado (ventas 40, 2 uds, costo 2x99, bruto -158, gastos 6, neto -164, pendiente 30)');

select pg_temp.check('41 Mes cerrado: no admite gastos nuevos',
  pg_temp.error_de(format($$insert into public.expenses (description, amount, expense_date) values ('tarde', 1, %L)$$,
                   (select v::date from pg_temp.t where k = 'mes_ant'))) is not null);

select pg_temp.check('42 Mes cerrado: no admite ventas nuevas con esa fecha',
  pg_temp.error_de(format($$select public.create_sale(gen_random_uuid(), '[{"product_id":"%s","quantity":1}]'::jsonb, null, null, %L::timestamptz)$$,
                   pg_temp.id('p_any'), (select v from pg_temp.t where k = 'mes_ant'))) is not null);

select pg_temp.check('43 Storage: Any puede gestionar imágenes en su carpeta',
  public.can_manage_product_image(pg_temp.id('any') || '/' || pg_temp.id('p_any') || '/foto.webp'));

select pg_temp.check('44 Storage: Any NO puede gestionar imágenes de Even',
  not public.can_manage_product_image(pg_temp.id('even') || '/' || pg_temp.id('p_even') || '/foto.webp')
  and not public.can_manage_product_image(pg_temp.id('any') || '/' || pg_temp.id('p_even') || '/foto.webp'));

select pg_temp.check('45 Imagen con ruta de otro vendedor se rechaza en la tabla',
  pg_temp.error_de(format($$insert into public.product_images (product_id, storage_path) values (%L, 'otra/ruta/x.webp')$$,
                   pg_temp.id('p_any'))) is not null);

reset role;

-- ---------------------------------------------------------------------------
-- 46–49. Even no ve nada de Any
-- ---------------------------------------------------------------------------
select pg_temp.como(pg_temp.id('even'));
select pg_temp.check('46 Even no ve ventas de Any', (select count(*) from public.sales) = 0);
select pg_temp.check('47 Even no ve el detalle (costos) de ventas de Any', (select count(*) from public.sale_items) = 0);
select pg_temp.check('48 Even no ve cierres ni movimientos de Any',
  (select count(*) from public.monthly_closings) = 0
  and (select count(*) from public.inventory_movements where seller_id = pg_temp.id('any')) = 0);
select pg_temp.check('49 Even ve su propio gasto', (select count(*) from public.expenses) = 1);
reset role;

-- ---------------------------------------------------------------------------
-- 50–55. Administrador
-- ---------------------------------------------------------------------------
select pg_temp.como(pg_temp.id('admin'));
select pg_temp.check('50 Admin ve productos de todos los vendedores',
  (select count(*) from public.products where id in (pg_temp.id('p_any'), pg_temp.id('p_even'))) = 2);
select pg_temp.check('51 Admin ve ventas, gastos y cierres de todos',
  (select count(*) from public.sales where seller_id = pg_temp.id('any')) = 2
  and (select count(*) from public.expenses where seller_id in (pg_temp.id('any'), pg_temp.id('even'))) = 2
  and (select count(*) from public.monthly_closings where seller_id = pg_temp.id('any')) = 1);
select pg_temp.check('52 Admin puede crear y desactivar categorías',
  pg_temp.error_de($$insert into public.categories (name) values ('Hogar prueba annys')$$) is null
  and pg_temp.error_de($$update public.categories set active = false where name = 'Hogar prueba annys'$$) is null);
select pg_temp.check('53 Categoría con productos no se puede eliminar',
  pg_temp.error_de($$delete from public.categories where slug = 'categoria-prueba-annys'$$) is not null);
select pg_temp.check('54 Admin puede activar a un vendedor',
  pg_temp.error_de(format($$update public.profiles set active = true where id = %L$$, pg_temp.id('inactivo'))) is null);
update public.profiles set active = false where id = pg_temp.id('inactivo');
select pg_temp.check('55 Admin lee la auditoría', (select count(*) from public.audit_logs) > 0);
reset role;

-- ---------------------------------------------------------------------------
-- 56. Usuario inactivo
-- ---------------------------------------------------------------------------
select pg_temp.como(pg_temp.id('inactivo'));
select pg_temp.check('56 Usuario inactivo no puede crear productos',
  pg_temp.error_de($$insert into public.products (category_id, name, sale_price) values
                     ((select id from public.categories where active limit 1), 'No debería', 1)$$) is not null);
reset role;

-- ---------------------------------------------------------------------------
-- 57–66. Visitante sin sesión (anon)
-- ---------------------------------------------------------------------------
update public.products set active = false where id = pg_temp.id('p_even');
select pg_temp.como(null);
select pg_temp.check('57 Público ve solo categorías activas',
  (select count(*) from public.categories where not active) = 0
  and (select count(*) from public.categories) >= 1);
select pg_temp.check('58 Público NO puede leer la tabla products (costos)',
  pg_temp.error_de($$select cost_price from public.products$$) is not null);
select pg_temp.check('59 Público NO puede leer perfiles, ventas, gastos ni cierres',
  pg_temp.error_de($$select 1 from public.profiles$$) is not null
  and pg_temp.error_de($$select 1 from public.sales$$) is not null
  and pg_temp.error_de($$select 1 from public.expenses$$) is not null
  and pg_temp.error_de($$select 1 from public.monthly_closings$$) is not null
  and pg_temp.error_de($$select 1 from public.inventory_movements$$) is not null);
select pg_temp.check('60 Catálogo público muestra productos activos',
  exists (select 1 from public.catalog_products where id = pg_temp.id('p_any')));
select pg_temp.check('61 Catálogo público oculta productos desactivados',
  not exists (select 1 from public.catalog_products where id = pg_temp.id('p_even')));
select pg_temp.check('62 Catálogo público no expone costo ni stock exacto',
  not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'catalog_products'
                and column_name in ('cost_price', 'stock', 'minimum_stock')));
select pg_temp.check('63 Público no puede modificar datos a través de las vistas',
  pg_temp.error_de($$update public.catalog_sellers set whatsapp_number = '1'$$) is not null
  and pg_temp.error_de($$update public.catalog_products set sale_price = 0$$) is not null);
select pg_temp.check('64 Público no puede registrar ventas',
  pg_temp.error_de($$select public.create_sale(gen_random_uuid(), '[]'::jsonb)$$) is not null);
select pg_temp.check('65 Público no puede crear categorías',
  pg_temp.error_de($$insert into public.categories (name) values ('x')$$) is not null);
select pg_temp.check('66 Público no puede gestionar imágenes en Storage',
  pg_temp.error_de($$select public.can_manage_product_image('a/b/c')$$) is not null);
reset role;


    $pruebas$;

    select jsonb_agg(to_jsonb(r) order by r.n) into v_resultados from pg_temp.resultados r;
    -- Error intencional: revierte TODO lo que hicieron las pruebas.
    raise exception using errcode = 'P0099', message = 'annys_revertir_pruebas';
  exception when sqlstate 'P0099' then
    null;
  end;

  return query
    select 0, 'RESUMEN: ' || count(*) filter (where (x ->> 'ok')::boolean) || ' de ' || count(*) || ' pruebas OK',
           bool_and((x ->> 'ok')::boolean), null::text
    from jsonb_array_elements(v_resultados) x
    union all
    select (x ->> 'n')::int, x ->> 'prueba', (x ->> 'ok')::boolean, x ->> 'detalle'
    from jsonb_array_elements(v_resultados) x;
end;
$ejecutor$;

select * from pg_temp.ejecutar_pruebas() order by (n = 0) desc, ok, n;
