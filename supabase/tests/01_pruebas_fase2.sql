-- =============================================================================
-- ANNYS · Pruebas de la Fase 2 sobre la ESTRUCTURA REAL (después de las correcciones)
-- =============================================================================
-- Cómo usarlo: pega TODO este archivo en Supabase → SQL Editor → Run.
-- · Usa los perfiles reales de Daniel, Any y Even, pero todo lo que crea
--   (productos, ventas, gastos, cierres, fotos) se DESHACE al terminar:
--   no deja ningún dato ni cambia roles, contraseñas o perfiles.
-- · Resultado: la fila 0 es el resumen; después, cada prueba con
--   ok = true (pasa), false (falla) o vacío (omitida, con el motivo).
--   Las que fallan aparecen primero.
-- · Simula cada sesión con "set local role" y el JWT, igual que la API.
-- · Requiere haber aplicado supabase/auditoria/02_aplicar_correcciones_fase2.sql
--   y el paso A de supabase/seed.sql (categorías).
-- =============================================================================

create temp table resultados (n serial, prueba text, ok boolean, detalle text);
grant all on resultados to public;
grant all on sequence resultados_n_seq to public;

create function pg_temp.check(p_prueba text, p_ok boolean, p_detalle text default null)
returns void language sql as $$
  insert into pg_temp.resultados (prueba, ok, detalle) values (p_prueba, coalesce(p_ok, false), p_detalle);
$$;

create function pg_temp.omitir(p_prueba text, p_detalle text)
returns void language sql as $$
  insert into pg_temp.resultados (prueba, ok, detalle) values (p_prueba, null, 'OMITIDA: ' || p_detalle);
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

-- Ejecuta una consulta de un valor y lo devuelve como texto (o 'ERROR …').
create function pg_temp.valor(p_sql text)
returns text language plpgsql as $$
declare v text;
begin
  execute p_sql into v;
  return v;
exception when others then
  return 'ERROR ' || sqlstate || ': ' || sqlerrm;
end;
$$;

create function pg_temp.como(p_user uuid)
returns void language plpgsql as $$
begin
  execute 'reset role';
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

-- Vuelve a la sesión del SQL Editor (postgres, sin usuario de la app).
create function pg_temp.sin_sesion()
returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '', true);
  perform set_config('request.jwt.claim.sub', '', true);
end;
$$;

grant execute on function pg_temp.sin_sesion() to public;
grant execute on function pg_temp.check(text, boolean, text), pg_temp.omitir(text, text),
  pg_temp.error_de(text), pg_temp.valor(text), pg_temp.como(uuid) to public;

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
create temp table t (k text primary key, v text) on commit drop;
grant all on t to public;
insert into t values
  ('daniel', 'f5b94f30-77db-4d0d-995d-658fe1fdf20e'),
  ('any',    '21e7b300-b488-4f63-8dcf-5a90f886abca'),
  ('even',   '5b7e6b1a-4ff0-4977-b00d-830da40d568b'),
  ('fecha_mes_pasado', ((date_trunc('month', now() at time zone 'America/Guayaquil') - interval '10 days')
                         at time zone 'America/Guayaquil')::text);

create function pg_temp.id(p_k text) returns uuid language sql stable as $$
  select case when v ~ '^[0-9a-f-]{36}$' then v::uuid end from pg_temp.t where k = p_k
$$;
create function pg_temp.v(p_k text) returns text language sql stable as $$
  select v from pg_temp.t where k = p_k
$$;
create function pg_temp.guardar(p_k text, p_v text) returns void language sql as $$
  insert into pg_temp.t values (p_k, p_v) on conflict (k) do update set v = excluded.v
$$;
grant execute on function pg_temp.id(text), pg_temp.v(text), pg_temp.guardar(text, text) to public;

-- ===========================================================================
-- A. Estructura (como postgres)
-- ===========================================================================
select pg_temp.check('A01 Existen las 11 tablas originales',
  (select count(*) from information_schema.tables where table_schema = 'public' and table_type = 'BASE TABLE'
     and table_name in ('profiles','categories','products','product_images','inventory_movements','sales',
                        'sale_items','expenses','monthly_closings','ai_insights','audit_logs')) = 11);
select pg_temp.check('A02 RLS activo en las 11 tablas',
  (select count(*) from pg_class c join pg_namespace s on s.oid = c.relnamespace
    where s.nspname = 'public' and c.relkind = 'r' and c.relrowsecurity
      and c.relname in ('profiles','categories','products','product_images','inventory_movements','sales',
                        'sale_items','expenses','monthly_closings','ai_insights','audit_logs')) = 11);
select pg_temp.check('A03 Daniel admin, Any y Even seller, los tres activos (sin cambios)',
  (select count(*) from public.profiles where active and (
     (id = pg_temp.id('daniel') and role = 'admin') or
     (id = pg_temp.id('any') and role = 'seller') or
     (id = pg_temp.id('even') and role = 'seller'))) = 3);
select pg_temp.check('A04 Funciones de negocio instaladas',
  (select count(distinct proname) from pg_proc where pronamespace = 'public'::regnamespace
     and proname in ('create_sale','return_sale','adjust_inventory','close_month','is_period_closed',
                     'is_active_user','can_manage_product_image','handle_new_user','audit_row_change')) = 9);
select pg_temp.check('A05 Vistas públicas instaladas',
  (select count(*) from pg_views where schemaname = 'public'
     and viewname in ('catalog_products','catalog_product_images','public_seller_contacts')) = 3);
select pg_temp.check('A06 Existen las 3 categorías iniciales',
  (select count(*) from public.categories where lower(name) in ('tecnología','bolsos y accesorios','joyería')) = 3);
select pg_temp.check('A07 Bucket product-images público, 5 MB, JPEG/PNG/WebP',
  exists (select 1 from storage.buckets where id = 'product-images' and public
            and file_size_limit = 5242880
            and allowed_mime_types @> array['image/jpeg','image/png','image/webp']));
select pg_temp.check('A08 Triggers instalados (updated_at, auditoría, perfiles, guardias)',
  (select count(*) from pg_trigger where not tgisinternal and tgname in
     ('profiles_set_updated_at','products_set_updated_at','sales_set_updated_at','expenses_set_updated_at',
      'categories_set_updated_at','profiles_protect_fields','products_log_initial_stock','sales_guard_update',
      'expenses_guard_closed_period','products_audit','sales_audit','profiles_audit','on_auth_user_created')) = 13);

-- ===========================================================================
-- B. Datos de prueba (cada vendedor crea los suyos con su sesión)
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.guardar('p_any', pg_temp.valor($$insert into public.products (seller_id, category_id, name, cost_price, sale_price, stock)
  values (auth.uid(), (select id from public.categories where lower(name) = 'bolsos y accesorios'), 'PRUEBA Bolso Any', 5, 12, 10) returning id$$));
select pg_temp.guardar('p_any_priv', pg_temp.valor($$insert into public.products (seller_id, name, cost_price, sale_price, stock, active)
  values (auth.uid(), 'PRUEBA Privado Any', 3, 9, 4, false) returning id$$));
select pg_temp.como(pg_temp.id('even'));
select pg_temp.guardar('p_even', pg_temp.valor($$insert into public.products (seller_id, category_id, name, cost_price, sale_price, stock)
  values (auth.uid(), (select id from public.categories where lower(name) = 'joyería'), 'PRUEBA Anillo Even', 8, 20, 5) returning id$$));
select pg_temp.guardar('p_even_priv', pg_temp.valor($$insert into public.products (seller_id, name, cost_price, sale_price, stock, active)
  values (auth.uid(), 'PRUEBA Privado Even', 2, 6, 3, false) returning id$$));
select pg_temp.guardar('g_even', pg_temp.valor($$insert into public.expenses (seller_id, description, amount)
  values (auth.uid(), 'PRUEBA gasto Even', 4) returning id$$));
select pg_temp.guardar('v_even', pg_temp.valor($$select public.create_sale(gen_random_uuid(),
  jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_even'), 'quantity', 1)), 'Cliente Even') ->> 'sale_id'$$));
select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.guardar('p_dan', pg_temp.valor($$insert into public.products (seller_id, category_id, name, cost_price, sale_price, stock)
  values (auth.uid(), (select id from public.categories where lower(name) = 'tecnología'), 'PRUEBA Audífonos Daniel', 10, 25, 2) returning id$$));
select pg_temp.como(pg_temp.id('any'));
select pg_temp.guardar('g_any', pg_temp.valor($$insert into public.expenses (seller_id, description, amount)
  values (auth.uid(), 'PRUEBA gasto Any', 3) returning id$$));
select pg_temp.guardar('req1', gen_random_uuid()::text);
select pg_temp.guardar('v_any', pg_temp.valor($$select public.create_sale(pg_temp.id('req1'),
  jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_any'), 'quantity', 3)),
  'Cliente Any', null, now(), 0, 10, 'efectivo') ->> 'sale_id'$$));
select pg_temp.sin_sesion();

select pg_temp.check('B01 Cada vendedor pudo crear sus productos, gastos y ventas',
  pg_temp.id('p_any') is not null and pg_temp.id('p_any_priv') is not null and pg_temp.id('p_even') is not null
  and pg_temp.id('p_even_priv') is not null and pg_temp.id('p_dan') is not null and pg_temp.id('g_any') is not null
  and pg_temp.id('g_even') is not null and pg_temp.id('v_any') is not null and pg_temp.id('v_even') is not null,
  (select string_agg(k || '=' || v, ' | ') from pg_temp.t where v like 'ERROR%'));

-- ===========================================================================
-- Prueba 1 · Daniel ve todo
-- ===========================================================================
select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.check('01 Daniel ve los productos de los 3 (incluidos privados)',
  (select count(*) from public.products where id in (pg_temp.id('p_any'), pg_temp.id('p_any_priv'),
     pg_temp.id('p_even'), pg_temp.id('p_even_priv'), pg_temp.id('p_dan'))) = 5);
select pg_temp.check('01 Daniel ve las ventas, el detalle y los gastos de Any y Even',
  (select count(*) from public.sales where id in (pg_temp.id('v_any'), pg_temp.id('v_even'))) = 2
  and (select count(*) from public.sale_items where sale_id in (pg_temp.id('v_any'), pg_temp.id('v_even'))) = 2
  and (select count(*) from public.expenses where id in (pg_temp.id('g_any'), pg_temp.id('g_even'))) = 2);
select pg_temp.check('01 Daniel ve movimientos de inventario, perfiles y bitácora',
  (select count(distinct seller_id) from public.inventory_movements
     where product_id in (pg_temp.id('p_any'), pg_temp.id('p_even'), pg_temp.id('p_dan'))) = 3
  and (select count(*) from public.profiles where id in (pg_temp.id('daniel'), pg_temp.id('any'), pg_temp.id('even'))) = 3
  and exists (select 1 from public.audit_logs where entity_id = pg_temp.id('v_any')));
select pg_temp.check('01 Daniel puede registrar una venta a nombre de Any',
  pg_temp.valor($$select public.create_sale(gen_random_uuid(),
    jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_any'), 'quantity', 1)),
    null, null, now(), 0, 0, null, 'venta del admin', pg_temp.id('any')) ->> 'duplicated'$$) = 'false');
-- Se devuelve para no alterar el resto de pruebas.
select pg_temp.guardar('v_dan_any', (select id::text from public.sales where notes = 'venta del admin' and seller_id = pg_temp.id('any')));
select pg_temp.check('01 Daniel puede devolver esa venta',
  pg_temp.valor($$select (public.return_sale(pg_temp.id('v_dan_any'), 'prueba')).sale_status$$) = 'returned');

-- ===========================================================================
-- Pruebas 2 y 3 · Any y Even solo ven lo suyo
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.check('02 Any solo ve sus productos',
  (select count(*) from public.products where id in (pg_temp.id('p_any'), pg_temp.id('p_any_priv'))) = 2
  and not exists (select 1 from public.products where seller_id <> pg_temp.id('any')));
select pg_temp.check('02 Any solo ve sus ventas, detalle, gastos, movimientos y cierres',
  not exists (select 1 from public.sales where seller_id <> pg_temp.id('any'))
  and not exists (select 1 from public.sale_items si where not exists (select 1 from public.sales s where s.id = si.sale_id))
  and not exists (select 1 from public.expenses where seller_id <> pg_temp.id('any'))
  and not exists (select 1 from public.inventory_movements where seller_id <> pg_temp.id('any'))
  and not exists (select 1 from public.monthly_closings where seller_id <> pg_temp.id('any'))
  and exists (select 1 from public.sales where id = pg_temp.id('v_any')));
select pg_temp.check('02 Any solo ve su propio perfil y no lee la bitácora',
  (select count(*) from public.profiles) = 1 and (select id from public.profiles) = pg_temp.id('any')
  and not exists (select 1 from public.audit_logs));

select pg_temp.como(pg_temp.id('even'));
select pg_temp.check('03 Even solo ve sus productos',
  (select count(*) from public.products where id in (pg_temp.id('p_even'), pg_temp.id('p_even_priv'))) = 2
  and not exists (select 1 from public.products where seller_id <> pg_temp.id('even')));
select pg_temp.check('03 Even solo ve sus ventas, gastos, movimientos y cierres',
  not exists (select 1 from public.sales where seller_id <> pg_temp.id('even'))
  and not exists (select 1 from public.expenses where seller_id <> pg_temp.id('even'))
  and not exists (select 1 from public.inventory_movements where seller_id <> pg_temp.id('even'))
  and not exists (select 1 from public.monthly_closings where seller_id <> pg_temp.id('even'))
  and exists (select 1 from public.expenses where id = pg_temp.id('g_even')));
select pg_temp.check('03 Even solo ve su propio perfil y no lee la bitácora',
  (select count(*) from public.profiles) = 1 and not exists (select 1 from public.audit_logs));

-- ===========================================================================
-- Prueba 4 · Any no ve las ventas de Even
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.check('04 Any no ve la venta de Even ni su detalle',
  not exists (select 1 from public.sales where id = pg_temp.id('v_even'))
  and not exists (select 1 from public.sale_items where sale_id = pg_temp.id('v_even')));
select pg_temp.check('04 Any no puede modificar ni devolver la venta de Even',
  pg_temp.valor($$with u as (update public.sales set notes = 'x' where id = pg_temp.id('v_even') returning 1) select count(*) from u$$) = '0'
  and pg_temp.error_de($$select public.return_sale(pg_temp.id('v_even'))$$) is not null);
select pg_temp.check('04 Any no puede vender ni mover inventario de un producto de Even',
  pg_temp.error_de($$select public.create_sale(gen_random_uuid(),
    jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_even'), 'quantity', 1)))$$) is not null
  and pg_temp.error_de($$select public.adjust_inventory(pg_temp.id('p_even'), 'entry', 5)$$) is not null);
select pg_temp.check('04 Any no puede registrar ventas a nombre de Even',
  pg_temp.error_de($$select public.create_sale(gen_random_uuid(),
    jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_any'), 'quantity', 1)),
    null, null, now(), 0, 0, null, null, pg_temp.id('even'))$$) is not null);

-- ===========================================================================
-- Prueba 5 · Even no ve los productos privados de Any
-- ===========================================================================
select pg_temp.como(pg_temp.id('even'));
select pg_temp.check('05 Even no ve el producto inactivo de Any (ni en la tabla ni en el catálogo)',
  not exists (select 1 from public.products where id = pg_temp.id('p_any_priv'))
  and not exists (select 1 from public.catalog_products where id = pg_temp.id('p_any_priv')));
select pg_temp.check('05 Even no ve el costo del producto activo de Any',
  not exists (select 1 from public.products where id = pg_temp.id('p_any'))
  and not exists (select 1 from information_schema.columns where table_schema = 'public'
                   and table_name = 'catalog_products' and column_name = 'cost_price'));
select pg_temp.check('05 Even no puede editar ni crear productos de Any',
  pg_temp.valor($$with u as (update public.products set sale_price = 1 where id = pg_temp.id('p_any') returning 1) select count(*) from u$$) = '0'
  and pg_temp.error_de($$insert into public.products (seller_id, name, sale_price) values (pg_temp.id('any'), 'x', 1)$$) is not null);
select pg_temp.check('05 Con sesión, Even sí ve el catálogo completo (productos activos de todos)',
  (select count(*) from public.catalog_products where id in (pg_temp.id('p_any'), pg_temp.id('p_even'), pg_temp.id('p_dan'))) = 3);

-- ===========================================================================
-- Pruebas 6, 7 y 8 · Público sin sesión (anon)
-- ===========================================================================
select pg_temp.como(null);
select pg_temp.check('06 Público no lee costos de productos',
  pg_temp.error_de($$select cost_price from public.products limit 1$$) is not null);
select pg_temp.check('06 Público no lee ventas, detalle, gastos, cierres, movimientos, perfiles, bitácora ni IA',
  pg_temp.error_de($$select 1 from public.sales limit 1$$) is not null
  and pg_temp.error_de($$select 1 from public.sale_items limit 1$$) is not null
  and pg_temp.error_de($$select 1 from public.expenses limit 1$$) is not null
  and pg_temp.error_de($$select 1 from public.monthly_closings limit 1$$) is not null
  and pg_temp.error_de($$select 1 from public.inventory_movements limit 1$$) is not null
  and pg_temp.error_de($$select 1 from public.profiles limit 1$$) is not null
  and pg_temp.error_de($$select 1 from public.audit_logs limit 1$$) is not null
  and pg_temp.error_de($$select 1 from public.ai_insights limit 1$$) is not null);
select pg_temp.check('06 Público no puede usar las funciones de ventas, inventario ni cierre',
  pg_temp.error_de($$select public.create_sale(gen_random_uuid(), '[]'::jsonb)$$) is not null
  and pg_temp.error_de($$select public.adjust_inventory(pg_temp.id('p_any'), 'entry', 1)$$) is not null
  and pg_temp.error_de($$select public.close_month(2026, 1)$$) is not null);
select pg_temp.check('07 Público ve el catálogo: productos activos de vendedores activos',
  (select count(*) from public.catalog_products where id in (pg_temp.id('p_any'), pg_temp.id('p_even'), pg_temp.id('p_dan'))) = 3);
select pg_temp.check('07 Catálogo oculta productos inactivos y no expone costo ni stock exacto',
  not exists (select 1 from public.catalog_products where id in (pg_temp.id('p_any_priv'), pg_temp.id('p_even_priv')))
  and not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'catalog_products'
                   and column_name in ('cost_price', 'stock', 'minimum_stock'))
  and (select in_stock from public.catalog_products where id = pg_temp.id('p_any')));
select pg_temp.check('07 Público ve las categorías activas',
  (select count(*) from public.categories where lower(name) in ('tecnología','bolsos y accesorios','joyería')) = 3);
select pg_temp.check('08 Público consulta public_seller_contacts (incluye a Daniel, Any y Even)',
  (select count(*) from public.public_seller_contacts
     where id in (pg_temp.id('daniel'), pg_temp.id('any'), pg_temp.id('even'))) = 3);
select pg_temp.check('08 public_seller_contacts solo tiene id, nombre, WhatsApp y categorías (Fase 7), y es de solo lectura',
  (select array_agg(column_name::text order by column_name) from information_schema.columns
     where table_schema = 'public' and table_name = 'public_seller_contacts') = array['categories','full_name','id','whatsapp_number']
  and pg_temp.error_de($$update public.public_seller_contacts set whatsapp_number = '1'$$) is not null
  and pg_temp.error_de($$truncate public.public_seller_contacts$$) is not null);
select pg_temp.check('08 Público no puede modificar catálogo ni categorías',
  pg_temp.error_de($$update public.catalog_products set sale_price = 0$$) is not null
  and pg_temp.error_de($$insert into public.categories (name) values ('x')$$) is not null);
select pg_temp.sin_sesion();

-- ===========================================================================
-- Prueba 9 · Ningún vendedor puede hacerse administrador
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.check('09 Any no puede cambiarse el rol a admin',
  pg_temp.error_de($$update public.profiles set role = 'admin' where id = auth.uid()$$) is not null);
select pg_temp.check('09 Any no puede cambiar su estado ni su correo',
  pg_temp.error_de($$update public.profiles set active = false where id = auth.uid()$$) is not null
  and pg_temp.error_de($$update public.profiles set email = 'x@x.com' where id = auth.uid()$$) is not null);
select pg_temp.check('09 Any no puede editar el perfil de Even ni crear perfiles',
  pg_temp.valor($$with u as (update public.profiles set role = 'admin' where id = pg_temp.id('even') returning 1) select count(*) from u$$) = '0'
  and pg_temp.error_de($$insert into public.profiles (id, full_name, email, role) values (gen_random_uuid(), 'x', 'y@y.com', 'admin')$$) is not null);
select pg_temp.check('09 Any sí puede editar su nombre y WhatsApp',
  pg_temp.error_de($$update public.profiles set whatsapp_number = whatsapp_number, full_name = full_name where id = auth.uid()$$) is null);
select pg_temp.check('09 Any sigue siendo seller y no es admin',
  public.current_user_role() = 'seller' and not public.is_admin());
select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.check('09 No se puede dejar el sistema sin administrador activo',
  pg_temp.error_de($$update public.profiles set role = 'seller' where id = pg_temp.id('daniel')$$) is not null);
select pg_temp.sin_sesion();
select pg_temp.check('09 Los roles quedaron igual',
  (select count(*) from public.profiles where (id = pg_temp.id('daniel') and role = 'admin')
     or (id in (pg_temp.id('any'), pg_temp.id('even')) and role = 'seller')) = 3);

-- ===========================================================================
-- Prueba 10 · No se puede vender más que el stock
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.guardar('stock_antes', (select stock::text from public.products where id = pg_temp.id('p_any')));
select pg_temp.check('10 Vender más que el stock da error',
  pg_temp.error_de($$select public.create_sale(gen_random_uuid(),
    jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_any'), 'quantity', 999)))$$) like '%Stock insuficiente%');
select pg_temp.check('10 Dos líneas del mismo producto que juntas superan el stock dan error',
  pg_temp.error_de($$select public.create_sale(gen_random_uuid(), jsonb_build_array(
    jsonb_build_object('product_id', pg_temp.id('p_any'), 'quantity', 5),
    jsonb_build_object('product_id', pg_temp.id('p_any'), 'quantity', 5)))$$) like '%Stock insuficiente%');
select pg_temp.check('10 Tras el intento fallido el stock no cambió y no quedó venta a medias',
  (select stock from public.products where id = pg_temp.id('p_any'))::text = pg_temp.v('stock_antes')
  and (select count(*) from public.sales where seller_id = auth.uid()) = 2);
select pg_temp.check('10 Una salida manual mayor que el stock da error',
  pg_temp.error_de($$select public.adjust_inventory(pg_temp.id('p_any'), 'exit', 999)$$) like '%Stock insuficiente%');
select pg_temp.check('10 El stock no se puede editar directamente (ni el dueño del producto)',
  pg_temp.error_de($$update public.products set stock = 1000 where id = pg_temp.id('p_any')$$) is not null
  and pg_temp.error_de($$update public.products set seller_id = pg_temp.id('even') where id = pg_temp.id('p_any')$$) is not null);
select pg_temp.check('10 No se puede vender un producto inactivo ni cantidades no válidas',
  pg_temp.error_de($$select public.create_sale(gen_random_uuid(),
    jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_any_priv'), 'quantity', 1)))$$) is not null
  and pg_temp.error_de($$select public.create_sale(gen_random_uuid(),
    jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_any'), 'quantity', 0)))$$) is not null
  and pg_temp.error_de($$select public.create_sale(gen_random_uuid(), '[]'::jsonb)$$) is not null);
select pg_temp.check('10 Descuento mayor que el subtotal o pago mayor que el total dan error',
  pg_temp.error_de($$select public.create_sale(gen_random_uuid(),
    jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_any'), 'quantity', 1)), null, null, now(), 50)$$) is not null
  and pg_temp.error_de($$select public.create_sale(gen_random_uuid(),
    jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_any'), 'quantity', 1)), null, null, now(), 0, 50)$$) is not null);
select pg_temp.sin_sesion();
select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.guardar('v_dan', pg_temp.valor($$select public.create_sale(gen_random_uuid(),
  jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_dan'), 'quantity', 2)), null, null, now(), 0, 50) ->> 'sale_id'$$));
select pg_temp.check('10 Daniel vende todo su stock: queda en 0 y el catálogo lo marca sin stock',
  pg_temp.id('v_dan') is not null
  and (select stock from public.products where id = pg_temp.id('p_dan')) = 0
  and (select not in_stock from public.catalog_products where id = pg_temp.id('p_dan')),
  pg_temp.v('v_dan'));
select pg_temp.sin_sesion();

-- ===========================================================================
-- Prueba 11 · Ventas e inventario consistentes
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.check('11 La venta de Any descontó el stock (10 → 7)',
  (select stock from public.products where id = pg_temp.id('p_any')) = 7);
select pg_temp.check('11 El detalle copia nombre, precio y costo y calcula el total de línea',
  exists (select 1 from public.sale_items where sale_id = pg_temp.id('v_any') and product_id = pg_temp.id('p_any')
            and product_name = 'PRUEBA Bolso Any' and quantity = 3 and unit_price = 12 and unit_cost = 5 and line_total = 36));
select pg_temp.check('11 La venta tiene número, totales y estado de pago correctos',
  exists (select 1 from public.sales where id = pg_temp.id('v_any') and sale_number ~ '^V-[0-9]{6}$'
            and subtotal = 36 and discount = 0 and total = 36 and amount_paid = 10
            and payment_status = 'partial' and sale_status = 'completed'));
select pg_temp.check('11 Se registró el movimiento "sale" 10 → 7 enlazado a la venta',
  exists (select 1 from public.inventory_movements where product_id = pg_temp.id('p_any') and movement_type = 'sale'
            and quantity = 3 and previous_stock = 10 and new_stock = 7 and reference_id = pg_temp.id('v_any')));
select pg_temp.check('11 Repetir la venta con el mismo client_request_id no la duplica',
  pg_temp.valor($$select public.create_sale(pg_temp.id('req1'),
    jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_any'), 'quantity', 3))) ->> 'duplicated'$$) = 'true'
  and (select stock from public.products where id = pg_temp.id('p_any')) = 7
  and (select count(*) from public.sales where client_request_id = pg_temp.id('req1')) = 1);
select pg_temp.guardar('r_entrada', pg_temp.valor($$select (public.adjust_inventory(pg_temp.id('p_any'), 'entry', 5, 'compra')).new_stock$$));
select pg_temp.guardar('r_ajuste', pg_temp.valor($$select (public.adjust_inventory(pg_temp.id('p_any'), 'adjustment', 11, 'conteo')).quantity$$));
select pg_temp.check('11 Entrada y ajuste de inventario dejan movimiento (7 +5 = 12; conteo 11)',
  pg_temp.v('r_entrada') = '12' and pg_temp.v('r_ajuste') = '1'
  and (select stock from public.products where id = pg_temp.id('p_any')) = 11
  and exists (select 1 from public.inventory_movements where product_id = pg_temp.id('p_any')
                and movement_type = 'adjustment' and previous_stock = 12 and new_stock = 11),
  pg_temp.v('r_entrada') || ' / ' || pg_temp.v('r_ajuste'));
-- Fase 8: el pago ya no se edita directamente; se registra como abono.
select pg_temp.guardar('r_pago', pg_temp.error_de($$select public.register_payment(pg_temp.id('v_any'), 26)$$));
select pg_temp.check('11 Al registrar un pago (abono, Fase 8), el estado de pago se recalcula',
  pg_temp.v('r_pago') is null
  and (select payment_status from public.sales where id = pg_temp.id('v_any')) = 'paid', pg_temp.v('r_pago'));
select pg_temp.guardar('r_dev', pg_temp.valor($$select (public.return_sale(pg_temp.id('v_any'), 'cliente devolvió')).sale_status$$));
select pg_temp.check('11 La devolución repone el stock (11 → 14) y deja movimiento "return"',
  pg_temp.v('r_dev') = 'returned'
  and (select stock from public.products where id = pg_temp.id('p_any')) = 14
  and exists (select 1 from public.inventory_movements where reference_id = pg_temp.id('v_any')
                and movement_type = 'return' and previous_stock = 11 and new_stock = 14), pg_temp.v('r_dev'));
select pg_temp.check('11 Una venta devuelta no se puede devolver otra vez',
  pg_temp.error_de($$select public.return_sale(pg_temp.id('v_any'))$$) is not null);
select pg_temp.sin_sesion();
select pg_temp.check('11 En todos los productos de prueba, el último movimiento coincide con el stock',
  not exists (
    select 1 from public.products p
    where p.id in (pg_temp.id('p_any'), pg_temp.id('p_any_priv'), pg_temp.id('p_even'), pg_temp.id('p_even_priv'), pg_temp.id('p_dan'))
      and p.stock <> coalesce((
        select sum(case when m.movement_type in ('entry','return') then m.quantity
                        when m.movement_type in ('exit','sale') then -m.quantity
                        else m.new_stock - m.previous_stock end)
        from public.inventory_movements m where m.product_id = p.id), 0)));
select pg_temp.check('11 Un movimiento que no cuadra es rechazado por la base',
  pg_temp.error_de($$insert into public.inventory_movements (product_id, seller_id, movement_type, quantity, previous_stock, new_stock)
    values (pg_temp.id('p_any'), pg_temp.id('any'), 'entry', 5, 10, 99)$$) is not null);

-- ===========================================================================
-- Prueba 12 · El historial se mantiene intacto
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.check('12 Cambiar el precio o el nombre del producto no altera ventas pasadas',
  pg_temp.error_de($$update public.products set sale_price = 99, cost_price = 50, name = 'PRUEBA renombrado' where id = pg_temp.id('p_any')$$) is null
  and exists (select 1 from public.sale_items where sale_id = pg_temp.id('v_any')
                and unit_price = 12 and unit_cost = 5 and line_total = 36 and product_name = 'PRUEBA Bolso Any'));
select pg_temp.check('12 Un vendedor no puede crear, editar ni borrar el detalle de ventas',
  pg_temp.error_de($$insert into public.sale_items (sale_id, product_id, product_name, quantity, unit_price, unit_cost, line_total)
    values (pg_temp.id('v_any'), pg_temp.id('p_any'), 'x', 1, 1, 0, 1)$$) is not null
  and pg_temp.error_de($$update public.sale_items set unit_cost = 0 where sale_id = pg_temp.id('v_any')$$) is not null
  and pg_temp.error_de($$delete from public.sale_items where sale_id = pg_temp.id('v_any')$$) is not null);
select pg_temp.check('12 Un vendedor no puede crear ventas sin la función ni cambiar totales o estado',
  pg_temp.error_de($$insert into public.sales (seller_id, total) values (auth.uid(), 1)$$) is not null
  and pg_temp.error_de($$update public.sales set total = 1 where id = pg_temp.id('v_any')$$) is not null
  and pg_temp.error_de($$update public.sales set sale_status = 'completed' where id = pg_temp.id('v_any')$$) is not null
  and pg_temp.error_de($$delete from public.sales where id = pg_temp.id('v_any')$$) is not null);
select pg_temp.check('12 Un vendedor no puede crear, editar ni borrar movimientos de inventario',
  pg_temp.error_de($$insert into public.inventory_movements (product_id, seller_id, movement_type, quantity, previous_stock, new_stock)
    values (pg_temp.id('p_any'), auth.uid(), 'entry', 1, 0, 1)$$) is not null
  and pg_temp.error_de($$update public.inventory_movements set quantity = 1 where product_id = pg_temp.id('p_any')$$) is not null
  and pg_temp.error_de($$delete from public.inventory_movements where product_id = pg_temp.id('p_any')$$) is not null);
select pg_temp.check('12 Nadie desde la app puede escribir o borrar la bitácora ni borrar productos',
  pg_temp.error_de($$insert into public.audit_logs (action, entity_type) values ('x', 'y')$$) is not null
  and pg_temp.error_de($$delete from public.audit_logs$$) is not null
  and pg_temp.error_de($$delete from public.products where id = pg_temp.id('p_any')$$) is not null);
select pg_temp.sin_sesion();
select pg_temp.check('12 La bitácora registró la venta, el pago, la devolución y el cambio de precio',
  (select count(*) from public.audit_logs where entity_type = 'sales' and entity_id = pg_temp.id('v_any')) >= 3
  and exists (select 1 from public.audit_logs where entity_type = 'products' and entity_id = pg_temp.id('p_any')
                and action = 'update' and (old_data ->> 'sale_price')::numeric = 12 and (new_data ->> 'sale_price')::numeric = 99)
  and exists (select 1 from public.audit_logs where entity_id = pg_temp.id('v_any') and user_id = pg_temp.id('any')));

-- ===========================================================================
-- C. Cierre mensual
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.guardar('v_mes', pg_temp.valor($$select public.create_sale(gen_random_uuid(),
  jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_any'), 'quantity', 2)),
  null, null, pg_temp.v('fecha_mes_pasado')::timestamptz, 0, 198) ->> 'sale_id'$$));
select pg_temp.guardar('g_mes', pg_temp.valor($$insert into public.expenses (seller_id, description, amount, expense_date)
  values (auth.uid(), 'PRUEBA gasto mes pasado', 20, (pg_temp.v('fecha_mes_pasado')::timestamptz at time zone 'America/Guayaquil')::date) returning id$$));
select pg_temp.guardar('cierre', pg_temp.valor($$select (public.close_month(
  extract(year from pg_temp.v('fecha_mes_pasado')::timestamptz at time zone 'America/Guayaquil')::int,
  extract(month from pg_temp.v('fecha_mes_pasado')::timestamptz at time zone 'America/Guayaquil')::int)).id$$));
select pg_temp.check('C01 Any cierra el mes pasado con ventas, costo, gastos y utilidad correctos',
  exists (select 1 from public.monthly_closings where id = pg_temp.id('cierre') and seller_id = auth.uid()
            and total_sales = 198 and total_cost = 100 and gross_profit = 98 and total_expenses = 20
            and net_profit = 78 and amount_collected = 198 and amount_pending = 0
            and (snapshot ->> 'units_sold')::int = 2 and closed_by = auth.uid()),
  pg_temp.v('cierre') || ' / venta ' || pg_temp.v('v_mes') || ' / gasto ' || pg_temp.v('g_mes'));
select pg_temp.check('C02 Mes cerrado: no se puede vender, devolver ni tocar gastos con esa fecha',
  pg_temp.error_de($$select public.create_sale(gen_random_uuid(),
    jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_any'), 'quantity', 1)),
    null, null, pg_temp.v('fecha_mes_pasado')::timestamptz)$$) is not null
  and pg_temp.error_de($$select public.return_sale(pg_temp.id('v_mes'))$$) is not null
  and pg_temp.error_de($$update public.sales set notes = 'x' where id = pg_temp.id('v_mes')$$) is not null
  and pg_temp.error_de($$update public.expenses set amount = 1 where id = pg_temp.id('g_mes')$$) is not null
  and pg_temp.error_de($$delete from public.expenses where id = pg_temp.id('g_mes')$$) is not null
  and pg_temp.error_de($$insert into public.expenses (seller_id, description, amount, expense_date)
        values (auth.uid(), 'x', 1, (pg_temp.v('fecha_mes_pasado')::timestamptz at time zone 'America/Guayaquil')::date)$$) is not null);
select pg_temp.check('C03 No se puede cerrar dos veces el mismo mes ni el mes en curso',
  pg_temp.error_de($$select public.close_month(
    extract(year from pg_temp.v('fecha_mes_pasado')::timestamptz at time zone 'America/Guayaquil')::int,
    extract(month from pg_temp.v('fecha_mes_pasado')::timestamptz at time zone 'America/Guayaquil')::int)$$) is not null
  and pg_temp.error_de($$select public.close_month(extract(year from now())::int, extract(month from now())::int)$$) is not null);
select pg_temp.check('C04 Any no puede cerrar el mes de Even ni editar cierres',
  pg_temp.error_de($$select public.close_month(2020, 1, pg_temp.id('even'))$$) is not null
  and pg_temp.error_de($$update public.monthly_closings set total_sales = 0$$) is not null);
select pg_temp.como(pg_temp.id('even'));
select pg_temp.check('C05 Even no ve el cierre de Any',
  not exists (select 1 from public.monthly_closings where id = pg_temp.id('cierre')));
select pg_temp.sin_sesion();

-- ===========================================================================
-- D. Usuarios inactivos y nuevos
-- ===========================================================================
update public.profiles set active = false where id = pg_temp.id('even');   -- se revierte al final
select pg_temp.como(pg_temp.id('even'));
select pg_temp.check('D01 Un usuario desactivado ya no ve ni registra nada',
  not exists (select 1 from public.products) and not exists (select 1 from public.sales)
  and not exists (select 1 from public.expenses)
  and pg_temp.error_de($$select public.create_sale(gen_random_uuid(),
        jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('p_even'), 'quantity', 1)))$$) is not null
  and pg_temp.error_de($$insert into public.expenses (seller_id, description, amount) values (auth.uid(), 'x', 1)$$) is not null);
select pg_temp.sin_sesion();
select pg_temp.como(null);
select pg_temp.check('D02 Los productos de un vendedor desactivado salen del catálogo y de los contactos',
  not exists (select 1 from public.catalog_products where id = pg_temp.id('p_even'))
  and not exists (select 1 from public.public_seller_contacts where id = pg_temp.id('even')));
select pg_temp.sin_sesion();
update public.profiles set active = true where id = pg_temp.id('even');

select pg_temp.guardar('nuevo', gen_random_uuid()::text);
select pg_temp.guardar('nuevo_err', pg_temp.error_de($$insert into auth.users (id, email, instance_id, aud, role)
  values (pg_temp.id('nuevo'), 'prueba-' || pg_temp.v('nuevo') || '@ejemplo.invalid',
          '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated')$$));
select case when pg_temp.v('nuevo_err') is null then
  pg_temp.check('D03 Un usuario nuevo recibe perfil seller INACTIVO automáticamente',
    exists (select 1 from public.profiles where id = pg_temp.id('nuevo') and role = 'seller' and not active))
else
  pg_temp.omitir('D03 Un usuario nuevo recibe perfil seller INACTIVO automáticamente',
    'no se pudo crear un usuario de prueba en auth.users: ' || pg_temp.v('nuevo_err'))
end;

-- ===========================================================================
-- E. Imágenes de productos (tabla y Storage)
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.check('E01 Any registra una foto principal de su producto; una segunda principal da error',
  pg_temp.error_de($$insert into public.product_images (product_id, storage_path, is_primary)
    values (pg_temp.id('p_any'), pg_temp.v('any') || '/' || pg_temp.v('p_any') || '/a.webp', true)$$) is null
  and pg_temp.error_de($$insert into public.product_images (product_id, storage_path, is_primary)
    values (pg_temp.id('p_any'), pg_temp.v('any') || '/' || pg_temp.v('p_any') || '/b.webp', true)$$) is not null);
select pg_temp.check('E02 Any no puede añadir fotos a un producto de Even',
  pg_temp.error_de($$insert into public.product_images (product_id, storage_path)
    values (pg_temp.id('p_even'), 'x/y/z.webp')$$) is not null);
select pg_temp.check('E03 Storage: Any gestiona solo la carpeta de su producto',
  public.can_manage_product_image(pg_temp.v('any') || '/' || pg_temp.v('p_any') || '/a.webp')
  and not public.can_manage_product_image(pg_temp.v('even') || '/' || pg_temp.v('p_even') || '/a.webp')
  and not public.can_manage_product_image(pg_temp.v('any') || '/' || pg_temp.v('p_even') || '/a.webp')
  and not public.can_manage_product_image('a.webp'));
select pg_temp.check('E04 Storage: subir un archivo a la carpeta de otro vendedor es rechazado',
  pg_temp.error_de($$insert into storage.objects (bucket_id, name)
    values ('product-images', pg_temp.v('even') || '/' || pg_temp.v('p_even') || '/x.webp')$$) is not null);
select pg_temp.check('E05 Catálogo muestra la foto principal del producto',
  (select primary_image_path from public.catalog_products where id = pg_temp.id('p_any'))
    = pg_temp.v('any') || '/' || pg_temp.v('p_any') || '/a.webp');
select pg_temp.como(null);
select pg_temp.check('E06 Storage: el público no puede subir archivos',
  pg_temp.error_de($$insert into storage.objects (bucket_id, name)
    values ('product-images', pg_temp.v('any') || '/' || pg_temp.v('p_any') || '/y.webp')$$) is not null);
select pg_temp.sin_sesion();
    $pruebas$;

    select jsonb_agg(to_jsonb(r) order by r.n) into v_resultados from pg_temp.resultados r;
    -- Error intencional: revierte TODO lo que hicieron las pruebas.
    raise exception using errcode = 'P0099', message = 'annys_revertir_pruebas';
  exception when sqlstate 'P0099' then
    null;
  end;

  return query
    select 0,
           'RESUMEN: ' || count(*) filter (where (x ->> 'ok')::boolean) || ' OK, '
             || count(*) filter (where not (x ->> 'ok')::boolean) || ' fallidas, '
             || count(*) filter (where x ->> 'ok' is null) || ' omitidas (de ' || count(*) || ')',
           bool_and((x ->> 'ok')::boolean), null::text
    from jsonb_array_elements(v_resultados) x
    union all
    select (x ->> 'n')::int, x ->> 'prueba', (x ->> 'ok')::boolean, x ->> 'detalle'
    from jsonb_array_elements(v_resultados) x;
end;
$ejecutor$;

select * from pg_temp.ejecutar_pruebas() order by (n = 0) desc, coalesce(ok::int, 0.5), n;
