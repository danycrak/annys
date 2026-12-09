-- =============================================================================
-- ANNYS · Pruebas de la Fase 9 (reportes, rentabilidad y cierres mensuales)
-- =============================================================================
-- Cómo usarlo: pega TODO este archivo en Supabase → SQL Editor → Run.
-- · Usa los perfiles reales de Daniel, Any y Even. Todo lo que crea (productos,
--   ventas, pagos, gastos y CIERRES de prueba) se DESHACE al terminar: no deja datos.
-- · Las ventas de prueba se fechan en dic-2020 / ene-mar 2021 para no mezclarse
--   con datos reales; aun así los totales se comparan como diferencias (antes/después).
-- · Resultado: la fila 0 es el resumen; después cada prueba con ok = true o false.
-- · Requiere haber aplicado 06_aplicar_fase8_ventas.sql y 07_aplicar_fase9_reportes.sql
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
  ('even',   '5b7e6b1a-4ff0-4977-b00d-830da40d568b');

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

-- Atajos para las pruebas de ventas.
create function pg_temp.vender(p_items jsonb, p_desc numeric default 0, p_pagado numeric default 0,
                               p_metodo text default 'cash', p_fecha timestamptz default now(),
                               p_req uuid default gen_random_uuid(), p_vendedor uuid default null)
returns jsonb language sql as $$
  select public.create_sale(p_req, p_items, 'Cliente prueba', null, p_fecha, p_desc, p_pagado, p_metodo, 'PRUEBA F9', p_vendedor)
$$;
create function pg_temp.linea(p_prod text, p_cant integer) returns jsonb language sql stable as $$
  select jsonb_build_object('product_id', pg_temp.id(p_prod), 'quantity', p_cant)
$$;
create function pg_temp.item(p_venta text, p_prod text) returns uuid language sql stable security definer as $$
  select si.id from public.sale_items si where si.sale_id = pg_temp.id(p_venta) and si.product_id = pg_temp.id(p_prod)
$$;
create function pg_temp.stock(p_prod text) returns integer language sql stable security definer as $$
  select stock from public.products where id = pg_temp.id(p_prod)
$$;
grant execute on function pg_temp.vender(jsonb, numeric, numeric, text, timestamptz, uuid, uuid),
  pg_temp.linea(text, integer), pg_temp.item(text, text), pg_temp.stock(text) to public;


-- Lee un número de un resumen guardado (jsonb) y la diferencia entre dos resúmenes.
create function pg_temp.n(p_k text, p_f text) returns numeric language sql stable as $$
  select coalesce((pg_temp.v(p_k)::jsonb ->> p_f)::numeric, 0)
$$;
create function pg_temp.d(p_despues text, p_antes text, p_f text) returns numeric language sql stable as $$
  select pg_temp.n(p_despues, p_f) - pg_temp.n(p_antes, p_f)
$$;
create function pg_temp.ec(p_ts text) returns timestamptz language sql immutable as $$
  select (p_ts::timestamp at time zone 'America/Guayaquil')
$$;
grant execute on function pg_temp.n(text, text), pg_temp.d(text, text, text), pg_temp.ec(text) to public;

-- ===========================================================================
-- A. Estructura (como postgres)
-- ===========================================================================
select pg_temp.check('A01 Funciones de informe: solo usuarios con sesión; las internas, nadie de la app',
  has_function_privilege('authenticated', 'public.report_summary(date, date, uuid)', 'EXECUTE')
  and has_function_privilege('authenticated', 'public.report_series(date, date, uuid, text)', 'EXECUTE')
  and has_function_privilege('authenticated', 'public.report_products(date, date, uuid, uuid)', 'EXECUTE')
  and has_function_privilege('authenticated', 'public.report_sellers(date, date)', 'EXECUTE')
  and has_function_privilege('authenticated', 'public.rectify_month_closing(uuid, text)', 'EXECUTE')
  and not has_function_privilege('anon', 'public.report_summary(date, date, uuid)', 'EXECUTE')
  and not has_function_privilege('anon', 'public.report_products(date, date, uuid, uuid)', 'EXECUTE')
  and not has_function_privilege('anon', 'public.close_month(integer, integer, uuid)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.closing_figures(uuid, date, date)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.close_month_check(integer, integer, uuid)', 'EXECUTE'));
select pg_temp.check('A02 Cierres: la app solo puede leer; hay trigger de inmutabilidad e índice de cierre normal único',
  has_table_privilege('authenticated', 'public.monthly_closings', 'SELECT')
  and not has_table_privilege('authenticated', 'public.monthly_closings', 'INSERT')
  and not has_table_privilege('authenticated', 'public.monthly_closings', 'UPDATE')
  and not has_table_privilege('authenticated', 'public.monthly_closings', 'DELETE')
  and not has_table_privilege('anon', 'public.monthly_closings', 'SELECT')
  and exists (select 1 from pg_trigger where tgname = 'monthly_closings_immutable')
  and exists (select 1 from pg_indexes where indexname = 'monthly_closings_normal_unique_idx'));
select pg_temp.check('A03 Funciones de informe son SECURITY INVOKER (respetan la RLS)',
  not exists (select 1 from pg_proc where pronamespace = 'public'::regnamespace and prosecdef
              and proname in ('report_summary', 'report_series', 'report_products', 'report_expenses',
                              'report_sellers', 'report_sales_base', 'product_stock_at')));
select pg_temp.check('A04 Categorías de gasto restringidas a la lista oficial',
  exists (select 1 from pg_constraint where conname = 'expenses_category_check'));

-- ===========================================================================
-- B. Permisos por rol: Daniel, Any y Even
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.check('B01 Any sin indicar vendedor recibe SOLO sus datos',
  (public.report_summary('2026-01-01', '2026-12-31') ->> 'seller_id')::uuid = pg_temp.id('any'));
select pg_temp.check('B02 Any no puede pedir resumen, serie, productos, gastos ni cierres de Even',
  pg_temp.error_de($$select public.report_summary('2026-01-01', '2026-12-31', pg_temp.id('even'))$$) like '42501%'
  and pg_temp.error_de($$select * from public.report_series('2026-01-01', '2026-12-31', pg_temp.id('even'))$$) like '42501%'
  and pg_temp.error_de($$select * from public.report_products('2026-01-01', '2026-12-31', pg_temp.id('even'))$$) like '42501%'
  and pg_temp.error_de($$select * from public.report_expenses('2026-01-01', '2026-12-31', pg_temp.id('even'))$$) like '42501%'
  and pg_temp.error_de($$select public.preview_month_closing(2021, 1, pg_temp.id('even'))$$) like '42501%'
  and pg_temp.error_de($$select public.close_month(2021, 1, pg_temp.id('even'))$$) like '42501%');
select pg_temp.check('B03 Any no puede ver la comparativa de vendedores',
  pg_temp.error_de($$select * from public.report_sellers('2026-01-01', '2026-12-31')$$) like '42501%');
select pg_temp.check('B04 El análisis de productos de Any solo trae productos de Any',
  not exists (select 1 from public.report_products('2026-01-01', '2026-12-31') where seller_id <> pg_temp.id('any')));
select pg_temp.como(pg_temp.id('even'));
select pg_temp.check('B05 Even recibe solo lo suyo y no puede pedir datos de Any',
  (public.report_summary('2026-01-01', '2026-12-31') ->> 'seller_id')::uuid = pg_temp.id('even')
  and pg_temp.error_de($$select public.report_summary('2026-01-01', '2026-12-31', pg_temp.id('any'))$$) like '42501%'
  and not exists (select 1 from public.report_products('2026-01-01', '2026-12-31') where seller_id <> pg_temp.id('even')));
select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.check('B06 Daniel ve el consolidado y la comparativa incluye a Any y Even',
  (public.report_summary('2026-01-01', '2026-12-31') ->> 'seller_id') is null
  and (select count(*) from public.report_sellers('2026-01-01', '2026-12-31')
       where seller_id in (pg_temp.id('any'), pg_temp.id('even'))) = 2);
select pg_temp.check('B07 Consolidado = suma de todos los vendedores (ventas netas, costo, gastos, cobrado)',
  (select sum((summary ->> 'net_sales')::numeric) from public.report_sellers('2026-01-01', '2026-12-31'))
    = (public.report_summary('2026-01-01', '2026-12-31') ->> 'net_sales')::numeric
  and (select sum((summary ->> 'cost_of_sales')::numeric) from public.report_sellers('2026-01-01', '2026-12-31'))
    = (public.report_summary('2026-01-01', '2026-12-31') ->> 'cost_of_sales')::numeric
  and (select sum((summary ->> 'expenses')::numeric) from public.report_sellers('2026-01-01', '2026-12-31'))
    = (public.report_summary('2026-01-01', '2026-12-31') ->> 'expenses')::numeric
  and (select sum((summary ->> 'collected')::numeric) from public.report_sellers('2026-01-01', '2026-12-31'))
    = (public.report_summary('2026-01-01', '2026-12-31') ->> 'collected')::numeric,
  public.report_summary('2026-01-01', '2026-12-31')::text);
select pg_temp.check('B08 Rangos inválidos rechazados (inicio > fin, más de 366 días)',
  pg_temp.error_de($$select public.report_summary('2026-02-01', '2026-01-01')$$) like '%posterior%'
  and pg_temp.error_de($$select public.report_summary('2024-01-01', '2026-01-01')$$) like '%366%');

-- ===========================================================================
-- C. Integridad financiera (mes de prueba: enero 2021, vendedora Any)
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.guardar('ene0', public.report_summary('2021-01-01', '2021-01-31')::text);
select pg_temp.guardar('feb0', public.report_summary('2021-02-01', '2021-02-28')::text);
select pg_temp.guardar('p1', pg_temp.valor($$insert into public.products (seller_id, name, cost_price, sale_price, stock, minimum_stock)
  values (auth.uid(), 'PRUEBA F9 Bolso', 5, 12, 20, 2) returning id$$));
select pg_temp.guardar('p2', pg_temp.valor($$insert into public.products (seller_id, name, cost_price, sale_price, stock, minimum_stock)
  values (auth.uid(), 'PRUEBA F9 Mochila', 10, 30, 5, 1) returning id$$));
-- S1: 2 bolsos + 1 mochila = 54, descuento 4 → total 50, pago inicial 20 (15-ene).
select pg_temp.guardar('s1', pg_temp.valor($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p1', 2), pg_temp.linea('p2', 1)),
  4, 20, 'cash', pg_temp.ec('2021-01-15 12:00')) ->> 'sale_id'$$));
-- S2: 1 bolso = 12, pagado completo (20-ene).
select pg_temp.guardar('s2', pg_temp.valor($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p1', 1)),
  0, 12, 'transfer', pg_temp.ec('2021-01-20 10:00')) ->> 'sale_id'$$));
-- S3: 1 mochila = 30 sin pago (22-ene), luego anulada.
select pg_temp.guardar('s3', pg_temp.valor($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p2', 1)),
  0, 0, 'cash', pg_temp.ec('2021-01-22 10:00')) ->> 'sale_id'$$));
select pg_temp.guardar('r_s3', pg_temp.valor($$select public.cancel_sale(pg_temp.id('s3'), 'Cliente no vino')::text$$));
-- Devolución parcial: 1 bolso de S1.
select pg_temp.guardar('r_s1', pg_temp.valor($$select public.return_sale_items(pg_temp.id('s1'),
  jsonb_build_array(jsonb_build_object('sale_item_id', pg_temp.item('s1', 'p1'), 'quantity', 1)), 'Defecto de fábrica')::text$$));
-- Abono de 10 a S1 el 3 de febrero (cuenta como cobrado de FEBRERO).
select pg_temp.guardar('r_ab', pg_temp.valor($$select public.register_payment(pg_temp.id('s1'), 10, pg_temp.ec('2021-02-03 09:00'), 'cash')::text$$));
-- Gasto de enero.
select pg_temp.guardar('g1', pg_temp.valor($$insert into public.expenses (seller_id, description, expense_category, amount, expense_date)
  values (auth.uid(), 'PRUEBA F9 taxi', 'Transporte', 7.50, '2021-01-10') returning id$$));
select pg_temp.guardar('dev_s1', (select public.sale_returned_amount(pg_temp.id('s1'))::text));
select pg_temp.guardar('ene1', public.report_summary('2021-01-01', '2021-01-31')::text);
select pg_temp.guardar('feb1', public.report_summary('2021-02-01', '2021-02-28')::text);

select pg_temp.check('C01 Ventas brutas +62 (50 + 12); la venta anulada NO cuenta y se informa aparte',
  pg_temp.d('ene1', 'ene0', 'gross_sales') = 62 and pg_temp.d('ene1', 'ene0', 'cancelled_count') = 1
  and pg_temp.d('ene1', 'ene0', 'sales_count') = 2,
  pg_temp.v('r_s3'));
select pg_temp.check('C02 Ventas netas = brutas − devolución (devolución proporcional al descuento)',
  pg_temp.d('ene1', 'ene0', 'returns') = pg_temp.v('dev_s1')::numeric
  and pg_temp.d('ene1', 'ene0', 'net_sales') = 62 - pg_temp.v('dev_s1')::numeric
  and pg_temp.v('dev_s1')::numeric = round(12 * 50 / 54.0, 2),
  'devuelto ' || pg_temp.v('dev_s1'));
select pg_temp.check('C03 Costo de ventas con costo histórico, restando lo devuelto: (2−1)×5 + 10 + 5 = 20',
  pg_temp.d('ene1', 'ene0', 'cost_of_sales') = 20 and pg_temp.d('ene1', 'ene0', 'units_sold') = 3);
select pg_temp.check('C04 Ganancia bruta = netas − costo; resultado = ganancia − gastos (gasto +7.50)',
  pg_temp.n('ene1', 'gross_profit') = pg_temp.n('ene1', 'net_sales') - pg_temp.n('ene1', 'cost_of_sales')
  and pg_temp.n('ene1', 'result') = pg_temp.n('ene1', 'gross_profit') - pg_temp.n('ene1', 'expenses')
  and pg_temp.d('ene1', 'ene0', 'expenses') = 7.50);
select pg_temp.check('C05 Cobrado por FECHA DE PAGO: enero +32 (20 + 12), febrero +10 (abono del 3-feb)',
  pg_temp.d('ene1', 'ene0', 'collected') = 32 and pg_temp.d('feb1', 'feb0', 'collected') = 10
  and pg_temp.d('feb1', 'feb0', 'net_sales') = 0);
select pg_temp.check('C06 El saldo pendiente no se confunde con lo cobrado: pendiente S1 = neto − 30',
  pg_temp.d('ene1', 'ene0', 'pending_period') = (50 - pg_temp.v('dev_s1')::numeric) - 30
  and pg_temp.d('ene1', 'ene0', 'collected') = 32);
-- Comprar mercadería (entrada de inventario) no es gasto ni cambia el resultado.
select pg_temp.guardar('r_ent', pg_temp.valor($$select public.adjust_inventory(pg_temp.id('p1'), 'entry', 5, 'Compra a proveedor')::text$$));
select pg_temp.guardar('ene2', public.report_summary('2021-01-01', '2021-01-31')::text);
select pg_temp.check('C07 Una compra de stock no cambia gastos, costo ni resultado (no hay doble conteo)',
  pg_temp.v('ene2') = pg_temp.v('ene1') and pg_temp.stock('p1') = 20 - 3 + 1 + 5, pg_temp.v('r_ent'));
select pg_temp.check('C08 Por producto: el bolso suma 2 unidades netas y la suma de ingresos ≈ ventas netas (±0.02)',
  (select units_sold from public.report_products('2021-01-01', '2021-01-31') where product_id = pg_temp.id('p1')) = 2
  and (select units_sold from public.report_products('2021-01-01', '2021-01-31') where product_id = pg_temp.id('p2')) = 1
  and abs((select sum(revenue) from public.report_products('2021-01-01', '2021-01-31')
           where product_id in (pg_temp.id('p1'), pg_temp.id('p2')))
          - pg_temp.d('ene1', 'ene0', 'net_sales')) <= 0.02
  and (select sum(cost_of_sales) from public.report_products('2021-01-01', '2021-01-31')
       where product_id in (pg_temp.id('p1'), pg_temp.id('p2'))) = 20);
select pg_temp.check('C09 La serie mensual coincide con el resumen (enero netas; febrero cobrado)',
  (select net_sales from public.report_series('2021-01-01', '2021-02-28', null, 'month') where bucket = '2021-01-01')
    = pg_temp.n('ene1', 'net_sales')
  and (select collected from public.report_series('2021-01-01', '2021-02-28', null, 'month') where bucket = '2021-02-01')
    = pg_temp.n('feb1', 'collected'));
select pg_temp.check('C10 Gastos por categoría incluyen Transporte 7.50 de enero',
  (select total from public.report_expenses('2021-01-01', '2021-01-31') where category = 'Transporte') >= 7.50);

-- ===========================================================================
-- D. Fechas: medianoche, fin de mes y cambio de año (hora de Ecuador, UTC−5)
-- ===========================================================================
select pg_temp.guardar('dic0', public.report_summary('2020-12-01', '2020-12-31')::text);
select pg_temp.guardar('p3', pg_temp.valor($$insert into public.products (seller_id, name, cost_price, sale_price, stock, minimum_stock)
  values (auth.uid(), 'PRUEBA F9 Llavero', 1, 3, 10, 0) returning id$$));
-- 31-dic-2020 23:59 en Ecuador = 1-ene-2021 04:59 UTC → debe contar en DICIEMBRE 2020.
select pg_temp.guardar('sd1', pg_temp.valor($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p3', 1)),
  0, 3, 'cash', pg_temp.ec('2020-12-31 23:59')) ->> 'sale_id'$$));
-- 1-ene-2021 00:00 en Ecuador → ENERO.
select pg_temp.guardar('sd2', pg_temp.valor($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p3', 2)),
  0, 6, 'cash', pg_temp.ec('2021-01-01 00:00')) ->> 'sale_id'$$));
-- 31-ene-2021 23:30 en Ecuador = 1-feb 04:30 UTC → ENERO, día 31.
select pg_temp.guardar('sd3', pg_temp.valor($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p3', 3)),
  0, 9, 'cash', pg_temp.ec('2021-01-31 23:30')) ->> 'sale_id'$$));
select pg_temp.guardar('dic1', public.report_summary('2020-12-01', '2020-12-31')::text);
select pg_temp.guardar('ene3', public.report_summary('2021-01-01', '2021-01-31')::text);
select pg_temp.guardar('feb3', public.report_summary('2021-02-01', '2021-02-28')::text);
select pg_temp.check('D01 Cambio de año: venta del 31-dic 23:59 (Ecuador) cuenta en diciembre 2020, no en enero',
  pg_temp.d('dic1', 'dic0', 'net_sales') = 3 and pg_temp.d('dic1', 'dic0', 'collected') = 3,
  pg_temp.v('sd1'));
select pg_temp.check('D02 Medianoche: venta del 1-ene 00:00 y del 31-ene 23:30 cuentan en enero; febrero no cambia',
  pg_temp.d('ene3', 'ene2', 'net_sales') = 15 and pg_temp.d('feb3', 'feb1', 'net_sales') = 0
  and pg_temp.d('feb3', 'feb1', 'collected') = 0);
select pg_temp.check('D03 Serie diaria: la venta de las 23:30 cae el día 31 y la de las 00:00 el día 1',
  (select net_sales from public.report_series('2021-01-31', '2021-02-01') where bucket = '2021-01-31') >= 9
  and (select net_sales from public.report_series('2021-01-01', '2021-01-01') where bucket = '2021-01-01') >= 6
  and (select sum(net_sales) from public.report_series('2020-12-31', '2021-01-01')) =
      (public.report_summary('2020-12-31', '2021-01-01') ->> 'net_sales')::numeric);
select pg_temp.check('D04 Un día suelto (hoy, 7 y 30 días) devuelve un periodo válido',
  (public.report_summary((now() at time zone 'America/Guayaquil')::date, (now() at time zone 'America/Guayaquil')::date) ->> 'from') is not null
  and (public.report_summary((now() at time zone 'America/Guayaquil')::date - 29, (now() at time zone 'America/Guayaquil')::date) ->> 'net_sales') is not null);

-- ===========================================================================
-- E. Cierres mensuales
-- ===========================================================================
select pg_temp.check('E01 No se puede cerrar el mes en curso',
  pg_temp.error_de($$select public.close_month(extract(year from now() at time zone 'America/Guayaquil')::int,
    extract(month from now() at time zone 'America/Guayaquil')::int)$$) like '%terminaron%');
select pg_temp.guardar('prev', pg_temp.valor($$select public.preview_month_closing(2021, 1)::text$$));
select pg_temp.check('E02 La vista previa no guarda nada y coincide con el resumen del mes',
  not exists (select 1 from public.monthly_closings where seller_id = pg_temp.id('any') and period_start = '2021-01-01')
  and pg_temp.n('prev', 'net_sales') = pg_temp.n('ene3', 'net_sales')
  and (pg_temp.v('prev')::jsonb ->> 'can_close')::boolean);
select pg_temp.guardar('c1', pg_temp.valor($$select (public.close_month(2021, 1)).id::text$$));
select pg_temp.check('E03 Any cierra enero 2021: cifras iguales al informe; cobrado por fecha de pago; versión 2',
  exists (select 1 from public.monthly_closings c where c.id = pg_temp.id('c1')
            and c.closing_kind = 'normal'
            and c.total_sales = pg_temp.n('ene3', 'net_sales')
            and c.total_cost = pg_temp.n('ene3', 'cost_of_sales')
            and c.gross_profit = pg_temp.n('ene3', 'gross_profit')
            and c.total_expenses = pg_temp.n('ene3', 'expenses')
            and c.net_profit = pg_temp.n('ene3', 'result')
            and c.amount_collected = pg_temp.n('ene3', 'payments')
            and (c.snapshot ->> 'formula_version')::int = 2
            and c.snapshot ? 'inventory' and c.snapshot ? 'products'),
  pg_temp.v('c1'));
select pg_temp.check('E04 Pendiente al cierre = saldo a fin de mes (el abono del 3-feb no se descuenta)',
  (select amount_pending from public.monthly_closings where id = pg_temp.id('c1'))
    = pg_temp.n('ene3', 'pending_period') + 10);
select pg_temp.check('E05 No se puede cerrar dos veces el mismo mes',
  pg_temp.error_de($$select public.close_month(2021, 1)$$) like '%ya está cerrado%');
select pg_temp.check('E06 Mes cerrado: no se registran ventas, gastos ni pagos con fecha de ese mes',
  pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p3', 1)), 0, 0, 'cash', pg_temp.ec('2021-01-25 10:00'))$$) like '42501%'
  and pg_temp.error_de($$insert into public.expenses (seller_id, description, expense_category, amount, expense_date)
        values (auth.uid(), 'PRUEBA F9 tarde', 'Otros', 1, '2021-01-28')$$) is not null
  and pg_temp.error_de($$select public.register_payment(pg_temp.id('s1'), 1, pg_temp.ec('2021-01-30 10:00'))$$) like '42501%cerrado%');
select pg_temp.check('E07 Mes cerrado: los demás datos de la venta siguen bloqueados (notas, anulación)',
  pg_temp.error_de($$update public.sales set notes = 'cambio' where id = pg_temp.id('s2')$$) like '42501%cerrado%'
  and pg_temp.error_de($$select public.cancel_sale(pg_temp.id('s2'), 'prueba')$$) like '42501%');
-- P9-A: cobrar HOY el saldo de una venta de un mes cerrado.
select pg_temp.guardar('r_post', pg_temp.valor($$select public.register_payment(pg_temp.id('s1'), 1, now(), 'cash')::text$$));
select pg_temp.check('E08 Se puede cobrar hoy el saldo de una venta de un mes cerrado; el cierre no cambia',
  (select amount_paid from public.sales where id = pg_temp.id('s1')) = 31
  and exists (select 1 from public.monthly_closings c where c.id = pg_temp.id('c1')
                and c.total_sales = pg_temp.n('ene3', 'net_sales') and c.amount_collected = pg_temp.n('ene3', 'payments'))
  and (public.report_summary('2021-01-01', '2021-01-31') ->> 'collected')::numeric = pg_temp.n('ene3', 'collected'),
  pg_temp.v('r_post'));
select pg_temp.check('E09 Any no puede modificar, borrar ni rectificar su cierre',
  pg_temp.error_de($$update public.monthly_closings set total_sales = 0 where id = pg_temp.id('c1')$$) like '42501%'
  and pg_temp.error_de($$delete from public.monthly_closings where id = pg_temp.id('c1')$$) like '42501%'
  and pg_temp.error_de($$select public.rectify_month_closing(pg_temp.id('c1'), 'Motivo suficientemente largo')$$) like '42501%');
select pg_temp.sin_sesion();
select pg_temp.check('E10 Ni siquiera el dueño de la base (SQL Editor) puede modificar o borrar un cierre',
  pg_temp.error_de($$update public.monthly_closings set total_sales = 0 where id = pg_temp.id('c1')$$) like '42501%'
  and pg_temp.error_de($$delete from public.monthly_closings where id = pg_temp.id('c1')$$) like '42501%');
select pg_temp.check('E11 La base impide un segundo cierre NORMAL del mismo periodo',
  pg_temp.error_de($$insert into public.monthly_closings (seller_id, period_start, period_end, total_sales, total_cost,
      gross_profit, total_expenses, net_profit, amount_collected, amount_pending, inventory_value, closed_by)
    select seller_id, period_start, period_end, 0, 0, 0, 0, 0, 0, 0, 0, closed_by
    from public.monthly_closings where id = pg_temp.id('c1')$$) like '23505%');
select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.check('E12 La rectificación exige un motivo de al menos 10 caracteres',
  pg_temp.error_de($$select public.rectify_month_closing(pg_temp.id('c1'), 'corto')$$) like '%10 caracteres%');
select pg_temp.guardar('c2', pg_temp.valor($$select (public.rectify_month_closing(pg_temp.id('c1'),
  'Se registró tarde una factura de transporte')).id::text$$));
select pg_temp.check('E13 Daniel rectifica: nuevo registro enlazado; el original se conserva intacto y queda sustituido',
  exists (select 1 from public.monthly_closings r where r.id = pg_temp.id('c2') and r.closing_kind = 'rectification'
            and r.rectifies_id = pg_temp.id('c1') and r.rectification_reason like 'Se registró%'
            and r.snapshot -> 'previous' ->> 'total_sales' is not null)
  and exists (select 1 from public.monthly_closings o where o.id = pg_temp.id('c1') and o.closing_kind = 'normal'
            and o.superseded_by = pg_temp.id('c2') and o.total_sales = pg_temp.n('ene3', 'net_sales')),
  pg_temp.v('c2'));
select pg_temp.check('E14 Un cierre ya sustituido no se vuelve a rectificar (se rectifica el vigente)',
  pg_temp.error_de($$select public.rectify_month_closing(pg_temp.id('c1'), 'Otra vez el mismo motivo')$$) like '%ya fue rectificado%');
-- Mes con pérdida: Even, marzo 2021, solo un gasto. Lo cierra Daniel (admin).
select pg_temp.como(pg_temp.id('even'));
select pg_temp.guardar('g_even', pg_temp.valor($$insert into public.expenses (seller_id, description, expense_category, amount, expense_date)
  values (auth.uid(), 'PRUEBA F9 publicidad', 'Marketing', 50, '2021-03-05') returning id$$));
select pg_temp.check('E15 Even no puede cerrar el mes de Any',
  pg_temp.error_de($$select public.close_month(2021, 3, pg_temp.id('any'))$$) like '42501%');
select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.guardar('c3', pg_temp.valor($$select (public.close_month(2021, 3, pg_temp.id('even'))).id::text$$));
select pg_temp.check('E16 Un mes con pérdida se puede cerrar (resultado negativo); el admin cierra a otro vendedor',
  exists (select 1 from public.monthly_closings where id = pg_temp.id('c3') and seller_id = pg_temp.id('even')
            and net_profit <= -50 and closed_by = pg_temp.id('daniel')),
  pg_temp.v('c3'));
select pg_temp.como(pg_temp.id('any'));
select pg_temp.check('E17 Any no ve los cierres de Even',
  not exists (select 1 from public.monthly_closings where seller_id = pg_temp.id('even')));

-- ===========================================================================
-- F. Inventario al final del periodo
-- ===========================================================================
select pg_temp.check('F01 Stock reconstruido: antes de los movimientos de hoy 0; después, el stock actual',
  public.product_stock_at(pg_temp.id('p1'), now()) = 0
  and public.product_stock_at(pg_temp.id('p1'), now() + interval '1 second') = pg_temp.stock('p1')
  and public.product_stock_at(pg_temp.id('p3'), now() + interval '1 second') = 10 - 6);

-- ===========================================================================
-- G. Gastos
-- ===========================================================================
select pg_temp.check('G01 Gasto con categoría fuera de la lista, sin descripción o con monto absurdo: rechazado',
  pg_temp.error_de($$insert into public.expenses (seller_id, description, expense_category, amount, expense_date)
      values (auth.uid(), 'PRUEBA F9 x', 'Mercadería', 1, '2021-04-01')$$) like '23514%'
  and pg_temp.error_de($$insert into public.expenses (seller_id, description, expense_category, amount, expense_date)
      values (auth.uid(), '  ', 'Otros', 1, '2021-04-01')$$) like '23514%'
  and pg_temp.error_de($$insert into public.expenses (seller_id, description, expense_category, amount, expense_date)
      values (auth.uid(), 'PRUEBA F9 x', 'Otros', 250000, '2021-04-01')$$) like '23514%');
select pg_temp.check('G02 Any no puede registrar gastos a nombre de Even',
  pg_temp.error_de($$insert into public.expenses (seller_id, description, expense_category, amount, expense_date)
      values (pg_temp.id('even'), 'PRUEBA F9 ajeno', 'Otros', 1, '2021-04-01')$$) like '42501%');

-- ===========================================================================
-- H. Público (sin sesión)
-- ===========================================================================
select pg_temp.como(null);
select pg_temp.check('H01 El público no puede usar informes ni cierres',
  pg_temp.error_de($$select public.report_summary('2026-01-01', '2026-01-31')$$) like '42501%'
  and pg_temp.error_de($$select * from public.report_products('2026-01-01', '2026-01-31')$$) like '42501%'
  and pg_temp.error_de($$select public.preview_month_closing(2021, 1)$$) like '42501%'
  and pg_temp.error_de($$select 1 from public.monthly_closings limit 1$$) like '42501%');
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
