-- =============================================================================
-- ANNYS · Pruebas de la Fase 8 (ventas, pagos, devoluciones e inventario)
-- =============================================================================
-- Cómo usarlo: pega TODO este archivo en Supabase → SQL Editor → Run.
-- · Usa los perfiles reales de Daniel, Any y Even. Todo lo que crea (productos,
--   ventas, pagos y devoluciones de prueba) se DESHACE al terminar: no deja datos.
--   Las pruebas de concurrencia (dos sesiones a la vez) se corren aparte; ver PRUEBAS_FASE_8.md.
-- · Resultado: la fila 0 es el resumen; después cada prueba con ok = true o false.
-- · Requiere haber aplicado supabase/auditoria/06_aplicar_fase8_ventas.sql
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
  select public.create_sale(p_req, p_items, 'Cliente prueba', null, p_fecha, p_desc, p_pagado, p_metodo, 'PRUEBA F8', p_vendedor)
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

-- ===========================================================================
-- A. Estructura (como postgres)
-- ===========================================================================
select pg_temp.check('A01 Existen sale_payments, sale_returns y sale_return_items con RLS activa',
  (select count(*) from pg_class where oid in ('public.sale_payments'::regclass, 'public.sale_returns'::regclass,
     'public.sale_return_items'::regclass) and relrowsecurity) = 3);
select pg_temp.check('A02 La app solo puede LEER las tablas nuevas; el público no puede nada',
  has_table_privilege('authenticated', 'public.sale_payments', 'SELECT')
  and not has_table_privilege('authenticated', 'public.sale_payments', 'INSERT')
  and not has_table_privilege('authenticated', 'public.sale_payments', 'UPDATE')
  and not has_table_privilege('authenticated', 'public.sale_payments', 'DELETE')
  and not has_table_privilege('authenticated', 'public.sale_returns', 'INSERT')
  and not has_table_privilege('authenticated', 'public.sale_return_items', 'INSERT')
  and not has_table_privilege('anon', 'public.sale_payments', 'SELECT')
  and not has_table_privilege('anon', 'public.sale_returns', 'SELECT')
  and not has_table_privilege('anon', 'public.sales_overview', 'SELECT'));
select pg_temp.check('A03 El monto pagado ya no se puede editar directamente (P8-02)',
  not has_column_privilege('authenticated', 'public.sales', 'amount_paid', 'UPDATE')
  and has_column_privilege('authenticated', 'public.sales', 'notes', 'UPDATE')
  and not has_table_privilege('authenticated', 'public.sales', 'DELETE')
  and not has_table_privilege('authenticated', 'public.sale_items', 'UPDATE'));
select pg_temp.check('A04 Funciones nuevas: solo usuarios con sesión; las internas, nadie de la app',
  has_function_privilege('authenticated', 'public.register_payment(uuid, numeric, timestamptz, text, text, text, uuid)', 'EXECUTE')
  and has_function_privilege('authenticated', 'public.void_payment(uuid, text)', 'EXECUTE')
  and has_function_privilege('authenticated', 'public.return_sale_items(uuid, jsonb, text, text, uuid)', 'EXECUTE')
  and has_function_privilege('authenticated', 'public.cancel_sale(uuid, text, text, uuid)', 'EXECUTE')
  and not has_function_privilege('anon', 'public.register_payment(uuid, numeric, timestamptz, text, text, text, uuid)', 'EXECUTE')
  and not has_function_privilege('anon', 'public.cancel_sale(uuid, text, text, uuid)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.process_sale_return(uuid, text, jsonb, text, text, uuid)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.recalc_sale_paid(uuid)', 'EXECUTE'));
select pg_temp.check('A05 sales_overview aplica la RLS de quien consulta (security_invoker)',
  exists (select 1 from pg_class where oid = 'public.sales_overview'::regclass
            and 'security_invoker=true' = any(reloptions)));
select pg_temp.check('A06 En todas las ventas existentes, monto pagado = abonos − reembolsos',
  not exists (select 1 from public.sales s
              where s.amount_paid <> coalesce((select sum(case p.kind when 'payment' then p.amount else -p.amount end)
                                               from public.sale_payments p
                                               where p.sale_id = s.id and p.voided_at is null), 0)),
  (select count(*) from public.sales)::text || ' ventas revisadas');
select pg_temp.check('A07 Existen las 3 cuentas (Daniel admin, Any y Even vendedoras)',
  (select count(*) from public.profiles where id = pg_temp.id('daniel') and role = 'admin' and active) = 1
  and (select count(*) from public.profiles where id in (pg_temp.id('any'), pg_temp.id('even')) and role = 'seller' and active) = 2);

-- Productos de prueba (cada vendedor crea los suyos).
select pg_temp.como(pg_temp.id('any'));
select pg_temp.guardar('p_any1', pg_temp.valor($$insert into public.products (seller_id, name, cost_price, sale_price, stock, minimum_stock)
  values (auth.uid(), 'PRUEBA F8 Bolso Any', 5, 12, 10, 1) returning id$$));
select pg_temp.guardar('p_any2', pg_temp.valor($$insert into public.products (seller_id, name, cost_price, sale_price, stock, minimum_stock)
  values (auth.uid(), 'PRUEBA F8 Cartera Any', 3, 8, 5, 1) returning id$$));
select pg_temp.guardar('p_any_inact', pg_temp.valor($$insert into public.products (seller_id, name, cost_price, sale_price, stock, minimum_stock, active)
  values (auth.uid(), 'PRUEBA F8 Inactivo Any', 1, 2, 5, 1, false) returning id$$));
select pg_temp.como(pg_temp.id('even'));
select pg_temp.guardar('p_even', pg_temp.valor($$insert into public.products (seller_id, name, cost_price, sale_price, stock, minimum_stock)
  values (auth.uid(), 'PRUEBA F8 Anillo Even', 6, 15, 2, 1) returning id$$));
select pg_temp.guardar('p_even2', pg_temp.valor($$insert into public.products (seller_id, name, cost_price, sale_price, stock, minimum_stock)
  values (auth.uid(), 'PRUEBA F8 Collar Even', 8, 20, 5, 1) returning id$$));
select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.guardar('p_dan', pg_temp.valor($$insert into public.products (seller_id, name, cost_price, sale_price, stock, minimum_stock)
  values (auth.uid(), 'PRUEBA F8 Audífonos Daniel', 50, 100, 3, 1) returning id$$));
select pg_temp.sin_sesion();
select pg_temp.check('A08 Se crearon los 6 productos de prueba',
  (select count(*) from public.products where id in (pg_temp.id('p_any1'), pg_temp.id('p_any2'), pg_temp.id('p_any_inact'),
     pg_temp.id('p_even'), pg_temp.id('p_even2'), pg_temp.id('p_dan'))) = 6,
  pg_temp.v('p_any1') || ' / ' || pg_temp.v('p_even') || ' / ' || pg_temp.v('p_dan'));

-- ===========================================================================
-- B. Registrar ventas
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.guardar('req_any', gen_random_uuid()::text);
select pg_temp.guardar('r_any', pg_temp.valor($$select pg_temp.vender(
  jsonb_build_array(pg_temp.linea('p_any1', 2), pg_temp.linea('p_any2', 1)), 2, 10, 'transfer', now(), pg_temp.id('req_any'))::text$$));
select pg_temp.guardar('v_any', (pg_temp.v('r_any')::jsonb ->> 'sale_id'));
select pg_temp.check('B01 Any vende 2 productos: total del servidor 2×12 + 8 − 2 = 30, pago parcial 10',
  exists (select 1 from public.sales where id = pg_temp.id('v_any') and seller_id = auth.uid()
            and subtotal = 32 and discount = 2 and total = 30 and amount_paid = 10
            and payment_status = 'partial' and sale_status = 'completed' and payment_method = 'transfer'),
  pg_temp.v('r_any'));
select pg_temp.check('B02 Precio y costo históricos guardados en sale_items',
  exists (select 1 from public.sale_items where sale_id = pg_temp.id('v_any') and product_id = pg_temp.id('p_any1')
            and quantity = 2 and unit_price = 12 and unit_cost = 5 and line_total = 24 and product_name = 'PRUEBA F8 Bolso Any')
  and exists (select 1 from public.sale_items where sale_id = pg_temp.id('v_any') and product_id = pg_temp.id('p_any2')
            and quantity = 1 and unit_price = 8 and unit_cost = 3 and line_total = 8));
select pg_temp.check('B03 Stock descontado (10→8, 5→4) con movimientos "sale" enlazados a la venta',
  pg_temp.stock('p_any1') = 8 and pg_temp.stock('p_any2') = 4
  and exists (select 1 from public.inventory_movements where reference_id = pg_temp.id('v_any') and product_id = pg_temp.id('p_any1')
                and movement_type = 'sale' and quantity = 2 and previous_stock = 10 and new_stock = 8 and created_by = auth.uid())
  and exists (select 1 from public.inventory_movements where reference_id = pg_temp.id('v_any') and product_id = pg_temp.id('p_any2')
                and movement_type = 'sale' and previous_stock = 5 and new_stock = 4));
select pg_temp.check('B04 El pago inicial quedó en el historial (10, transferencia, registrado por Any)',
  (select count(*) from public.sale_payments where sale_id = pg_temp.id('v_any')) = 1
  and exists (select 1 from public.sale_payments where sale_id = pg_temp.id('v_any') and kind = 'payment'
                and amount = 10 and method = 'transfer' and created_by = auth.uid()));
select pg_temp.check('B05 Enviar dos veces la misma venta no crea otra',
  (pg_temp.valor($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_any1', 2), pg_temp.linea('p_any2', 1)),
     2, 10, 'transfer', now(), pg_temp.id('req_any')) ->> 'duplicated'$$)) = 'true'
  and (select count(*) from public.sales where client_request_id = pg_temp.id('req_any')) = 1
  and pg_temp.stock('p_any1') = 8);
select pg_temp.check('B06 Any no puede vender un producto de Even',
  pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_even', 1)))$$) like '42501%otro vendedor%');
select pg_temp.check('B07 Any no puede registrar una venta a nombre de Even',
  pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_any1', 1)), 0, 0, 'cash', now(),
     gen_random_uuid(), pg_temp.id('even'))$$) like '42501%');
select pg_temp.check('B08 Cantidades cero o negativas rechazadas',
  pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_any1', 0)))$$) like '%mayor que cero%'
  and pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_any1', -3)))$$) like '%mayor que cero%');
select pg_temp.guardar('ventas_antes', (select count(*) from public.sales where seller_id = auth.uid())::text);
select pg_temp.check('B09 No se puede vender más de lo disponible',
  pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_any1', 9)))$$) like '%Stock insuficiente%');
select pg_temp.check('B10 Si una línea falla se revierte todo (la línea válida tampoco descuenta stock)',
  pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_any2', 1), pg_temp.linea('p_any1', 50)))$$) like '%Stock insuficiente%'
  and pg_temp.stock('p_any1') = 8 and pg_temp.stock('p_any2') = 4
  and (select count(*) from public.sales where seller_id = auth.uid())::text = pg_temp.v('ventas_antes'));
select pg_temp.check('B11 Producto inactivo rechazado',
  pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_any_inact', 1)))$$) like '%inactivo%');
select pg_temp.check('B12 Importes inválidos rechazados (descuento negativo, pagado mayor que total o negativo, 3 decimales)',
  pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_any1', 1)), -1)$$) like '%descuento%'
  and pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_any1', 1)), 0, 13)$$) like '%monto pagado%'
  and pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_any1', 1)), 0, -1)$$) like '%monto pagado%'
  and pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_any1', 1)), 0, 1.005)$$) like '%2 decimales%');
select pg_temp.check('B13 Venta sin productos rechazada',
  pg_temp.error_de($$select pg_temp.vender('[]'::jsonb)$$) like '%al menos un producto%');
select pg_temp.check('B14 Any no puede tocar el detalle, el total, el dueño, el estado ni borrar ventas',
  pg_temp.error_de($$update public.sale_items set unit_cost = 0 where sale_id = pg_temp.id('v_any')$$) like '42501%'
  and pg_temp.error_de($$insert into public.sale_items (sale_id, product_id, product_name, quantity, unit_price, unit_cost, line_total)
        values (pg_temp.id('v_any'), pg_temp.id('p_any1'), 'x', 1, 1, 0, 1)$$) like '42501%'
  and pg_temp.error_de($$update public.sales set total = 1 where id = pg_temp.id('v_any')$$) like '42501%'
  and pg_temp.error_de($$update public.sales set seller_id = pg_temp.id('even') where id = pg_temp.id('v_any')$$) like '42501%'
  and pg_temp.error_de($$update public.sales set sale_status = 'cancelled' where id = pg_temp.id('v_any')$$) like '42501%'
  and pg_temp.error_de($$delete from public.sales where id = pg_temp.id('v_any')$$) like '42501%'
  and pg_temp.error_de($$delete from public.sale_items where sale_id = pg_temp.id('v_any')$$) like '42501%');
select pg_temp.check('B15 Any sí puede corregir datos del cliente y observaciones',
  pg_temp.error_de($$update public.sales set customer_name = 'Cliente corregido', notes = 'nota' where id = pg_temp.id('v_any')$$) is null);
-- Cambiar el producto no altera la venta histórica.
select pg_temp.error_de($$update public.products set cost_price = 99, sale_price = 50 where id = pg_temp.id('p_any1')$$);
select pg_temp.check('B16 Cambiar precio y costo del producto no altera la venta registrada',
  exists (select 1 from public.sale_items where sale_id = pg_temp.id('v_any') and product_id = pg_temp.id('p_any1')
            and unit_price = 12 and unit_cost = 5 and line_total = 24)
  and (select total from public.sales where id = pg_temp.id('v_any')) = 30
  and (select sale_price from public.products where id = pg_temp.id('p_any1')) = 50);

select pg_temp.como(pg_temp.id('even'));
select pg_temp.guardar('v_even', pg_temp.valor($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_even', 1)), 0, 15, 'cash') ->> 'sale_id'$$));
select pg_temp.check('B17 Even vende y paga completo: estado "paid"',
  exists (select 1 from public.sales where id = pg_temp.id('v_even') and total = 15 and amount_paid = 15 and payment_status = 'paid'),
  pg_temp.v('v_even'));
select pg_temp.check('B18 Even no ve la venta de Any (ventas, detalle, pagos ni vista)',
  not exists (select 1 from public.sales where id = pg_temp.id('v_any'))
  and not exists (select 1 from public.sale_items where sale_id = pg_temp.id('v_any'))
  and not exists (select 1 from public.sale_payments where sale_id = pg_temp.id('v_any'))
  and not exists (select 1 from public.sales_overview where id = pg_temp.id('v_any'))
  and exists (select 1 from public.sales_overview where id = pg_temp.id('v_even')));
select pg_temp.check('B19 Even no puede editar la venta de Any',
  (select count(*) from (select 1 from public.sales where id = pg_temp.id('v_any')) x) = 0
  and pg_temp.valor($$with u as (update public.sales set notes = 'hack' where id = pg_temp.id('v_any') returning 1)
                      select count(*) from u$$) = '0');

select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.guardar('v_dan', pg_temp.valor($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_dan', 1))) ->> 'sale_id'$$));
select pg_temp.check('B20 Daniel vende lo suyo sin pago: estado "pending" y stock 3→2',
  exists (select 1 from public.sales where id = pg_temp.id('v_dan') and total = 100 and amount_paid = 0 and payment_status = 'pending')
  and pg_temp.stock('p_dan') = 2, pg_temp.v('v_dan'));
select pg_temp.check('B21 Daniel ve las ventas de los tres con el nombre del vendedor y el saldo',
  exists (select 1 from public.sales_overview where id = pg_temp.id('v_any') and seller_name is not null and balance = 20 and net_total = 30)
  and exists (select 1 from public.sales_overview where id = pg_temp.id('v_even') and balance = 0)
  and exists (select 1 from public.sales_overview where id = pg_temp.id('v_dan') and balance = 100)
  and exists (select 1 from public.sale_items where sale_id = pg_temp.id('v_any')));
select pg_temp.check('B22 Daniel no puede vender productos de Any a su propio nombre',
  pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_any2', 1)))$$) like '42501%otro vendedor%');

-- ===========================================================================
-- C. Pagos (venta de Any: total 30, pagado 10)
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.check('C01 Any no puede cambiar el monto pagado directamente',
  pg_temp.error_de($$update public.sales set amount_paid = 30 where id = pg_temp.id('v_any')$$) like '42501%');
select pg_temp.guardar('req_pago', gen_random_uuid()::text);
select pg_temp.guardar('r_pago1', pg_temp.valor($$select public.register_payment(pg_temp.id('v_any'), 5, now(), 'cash',
  'REC-001', 'abono', pg_temp.id('req_pago'))::text$$));
select pg_temp.check('C02 Abono de 5: pagado 15, saldo 15, estado parcial',
  exists (select 1 from public.sales_overview where id = pg_temp.id('v_any') and amount_paid = 15 and balance = 15
            and payment_status = 'partial')
  and exists (select 1 from public.sale_payments where sale_id = pg_temp.id('v_any') and amount = 5
                and reference = 'REC-001' and method = 'cash' and created_by = auth.uid()),
  pg_temp.v('r_pago1'));
select pg_temp.check('C03 Repetir el mismo abono (doble clic) no lo registra dos veces',
  (pg_temp.valor($$select public.register_payment(pg_temp.id('v_any'), 5, now(), 'cash', 'REC-001', 'abono',
     pg_temp.id('req_pago')) ->> 'duplicated'$$)) = 'true'
  and (select amount_paid from public.sales where id = pg_temp.id('v_any')) = 15);
select pg_temp.check('C04 Sobrepago rechazado (saldo 15, se intenta 15.01)',
  pg_temp.error_de($$select public.register_payment(pg_temp.id('v_any'), 15.01)$$) like '%supera el saldo%');
select pg_temp.check('C05 Montos y datos inválidos rechazados (0, negativo, 3 decimales, método, fecha futura o anterior)',
  pg_temp.error_de($$select public.register_payment(pg_temp.id('v_any'), 0)$$) like '%mayor que cero%'
  and pg_temp.error_de($$select public.register_payment(pg_temp.id('v_any'), -5)$$) like '%mayor que cero%'
  and pg_temp.error_de($$select public.register_payment(pg_temp.id('v_any'), 1.234)$$) like '%2 decimales%'
  and pg_temp.error_de($$select public.register_payment(pg_temp.id('v_any'), 1, now(), 'bitcoin')$$) like '%Método%'
  and pg_temp.error_de($$select public.register_payment(pg_temp.id('v_any'), 1, now() + interval '3 days')$$) like '%futura%'
  and pg_temp.error_de($$select public.register_payment(pg_temp.id('v_any'), 1, now() - interval '40 days')$$) like '%anterior a la venta%');

-- Se guarda un pago de la venta de prueba de Any (no depende de los datos reales de Even).
select pg_temp.guardar('pago_any_id', (select id::text from public.sale_payments
  where sale_id = pg_temp.id('v_any') and voided_at is null order by created_at, id limit 1));
select pg_temp.como(pg_temp.id('even'));
select pg_temp.check('C06 Even no puede abonar ni anular pagos en la venta de Any',
  pg_temp.error_de($$select public.register_payment(pg_temp.id('v_any'), 1)$$) like '42501%'
  and pg_temp.id('pago_any_id') is not null
  and pg_temp.error_de($$select public.void_payment(pg_temp.id('pago_any_id'), 'prueba')$$) like '42501%');

select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.guardar('r_pago_dan', pg_temp.valor($$select public.register_payment(pg_temp.id('v_any'), 5, now(), 'card')::text$$));
select pg_temp.check('C07 Daniel (admin) registra un abono en la venta de Any: pagado 20',
  (select amount_paid from public.sales where id = pg_temp.id('v_any')) = 20
  and exists (select 1 from public.sale_payments where sale_id = pg_temp.id('v_any') and created_by = auth.uid() and method = 'card'),
  pg_temp.v('r_pago_dan'));

select pg_temp.como(pg_temp.id('any'));
select pg_temp.guardar('pago_dan_id', (select id::text from public.sale_payments where sale_id = pg_temp.id('v_any') and method = 'card'));
select pg_temp.check('C08 Anular un abono exige motivo',
  pg_temp.error_de($$select public.void_payment(pg_temp.id('pago_dan_id'), ' ')$$) like '%motivo%');
select pg_temp.guardar('r_void', pg_temp.valor($$select public.void_payment(pg_temp.id('pago_dan_id'), 'Pago duplicado por error')::text$$));
select pg_temp.check('C09 Abono anulado: se conserva con motivo y responsable, pagado vuelve a 15',
  (select amount_paid from public.sales where id = pg_temp.id('v_any')) = 15
  and exists (select 1 from public.sale_payments where id = pg_temp.id('pago_dan_id') and voided_at is not null
                and voided_by = auth.uid() and void_reason = 'Pago duplicado por error')
  and (select count(*) from public.sale_payments where sale_id = pg_temp.id('v_any')) = 3,
  pg_temp.v('r_void'));
select pg_temp.check('C10 No se puede anular dos veces el mismo abono',
  pg_temp.error_de($$select public.void_payment(pg_temp.id('pago_dan_id'), 'otra vez')$$) like '%ya está anulado%');
select pg_temp.guardar('r_pago2', pg_temp.valor($$select public.register_payment(pg_temp.id('v_any'), 15, now(), 'transfer', 'TRF-77')::text$$));
select pg_temp.check('C11 Completar el pago: pagado 30, saldo 0, estado "paid"',
  exists (select 1 from public.sales_overview where id = pg_temp.id('v_any') and amount_paid = 30 and balance = 0
            and payment_status = 'paid'), pg_temp.v('r_pago2'));
select pg_temp.check('C12 Con la venta pagada, otro abono es rechazado',
  pg_temp.error_de($$select public.register_payment(pg_temp.id('v_any'), 0.01)$$) like '%supera el saldo%');

-- ===========================================================================
-- D. Devoluciones y anulaciones
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
-- p_any1 ahora cuesta 50 (cambiado en B16). Venta: 3 carteras (8) + 1 bolso (50) = 74, pagada completa.
select pg_temp.guardar('v_dev', pg_temp.valor($$select pg_temp.vender(
  jsonb_build_array(pg_temp.linea('p_any2', 3), pg_temp.linea('p_any1', 1)), 0, 74, 'cash') ->> 'sale_id'$$));
select pg_temp.check('D01 Venta para devoluciones: 74 pagada, stock cartera 4→1 y bolso 8→7',
  exists (select 1 from public.sales where id = pg_temp.id('v_dev') and total = 74 and payment_status = 'paid')
  and pg_temp.stock('p_any2') = 1 and pg_temp.stock('p_any1') = 7, pg_temp.v('v_dev'));
select pg_temp.guardar('req_dev', gen_random_uuid()::text);
select pg_temp.guardar('r_dev1', pg_temp.valor($$select public.return_sale_items(pg_temp.id('v_dev'),
  jsonb_build_array(jsonb_build_object('sale_item_id', pg_temp.item('v_dev', 'p_any2'), 'quantity', 1)),
  'No le gustó el color', 'cash', pg_temp.id('req_dev'))::text$$));
select pg_temp.check('D02 Devolución parcial de 1 cartera: devuelto 8, reembolso 8, venta sigue vigente',
  (pg_temp.v('r_dev1')::jsonb ->> 'returned_amount')::numeric = 8
  and (pg_temp.v('r_dev1')::jsonb ->> 'refund_amount')::numeric = 8
  and exists (select 1 from public.sales_overview where id = pg_temp.id('v_dev') and sale_status = 'completed'
                and has_partial_return and net_total = 66 and amount_paid = 66 and balance = 0 and returned_units = 1),
  pg_temp.v('r_dev1'));
select pg_temp.check('D03 Stock repuesto 1→2 con movimiento "return" compensatorio y responsable',
  pg_temp.stock('p_any2') = 2
  and exists (select 1 from public.inventory_movements where reference_id = pg_temp.id('v_dev') and product_id = pg_temp.id('p_any2')
                and movement_type = 'return' and quantity = 1 and previous_stock = 1 and new_stock = 2 and created_by = auth.uid()));
select pg_temp.check('D04 Quedó registro de la devolución (motivo, responsable, producto, cantidad) y del reembolso',
  exists (select 1 from public.sale_returns r join public.sale_return_items ri on ri.return_id = r.id
          where r.sale_id = pg_temp.id('v_dev') and r.kind = 'return' and r.reason = 'No le gustó el color'
            and r.created_by = auth.uid() and ri.product_id = pg_temp.id('p_any2') and ri.quantity = 1 and ri.unit_price = 8)
  and exists (select 1 from public.sale_payments where sale_id = pg_temp.id('v_dev') and kind = 'refund' and amount = 8));
select pg_temp.check('D05 La venta original y su detalle no cambiaron',
  exists (select 1 from public.sales where id = pg_temp.id('v_dev') and total = 74 and subtotal = 74)
  and (select sum(quantity) from public.sale_items where sale_id = pg_temp.id('v_dev')) = 4);
select pg_temp.check('D06 Repetir la misma devolución (doble clic) no devuelve stock otra vez',
  (pg_temp.valor($$select public.return_sale_items(pg_temp.id('v_dev'),
     jsonb_build_array(jsonb_build_object('sale_item_id', pg_temp.item('v_dev', 'p_any2'), 'quantity', 1)),
     'No le gustó el color', 'cash', pg_temp.id('req_dev')) ->> 'duplicated'$$)) = 'true'
  and pg_temp.stock('p_any2') = 2);
select pg_temp.check('D07 No se puede devolver más de lo que queda (quedan 2 carteras, se piden 3)',
  pg_temp.error_de($$select public.return_sale_items(pg_temp.id('v_dev'),
     jsonb_build_array(jsonb_build_object('sale_item_id', pg_temp.item('v_dev', 'p_any2'), 'quantity', 3)), 'prueba')$$)
     like '%Solo quedan 2%');
select pg_temp.check('D08 Devolución inválida: producto de otra venta, cantidad 0 o sin motivo',
  pg_temp.error_de($$select public.return_sale_items(pg_temp.id('v_dev'),
     jsonb_build_array(jsonb_build_object('sale_item_id', pg_temp.item('v_any', 'p_any1'), 'quantity', 1)), 'prueba')$$)
     like '%no pertenece%'
  and pg_temp.error_de($$select public.return_sale_items(pg_temp.id('v_dev'),
     jsonb_build_array(jsonb_build_object('sale_item_id', pg_temp.item('v_dev', 'p_any2'), 'quantity', 0)), 'prueba')$$)
     like '%mayor que cero%'
  and pg_temp.error_de($$select public.return_sale_items(pg_temp.id('v_dev'),
     jsonb_build_array(jsonb_build_object('sale_item_id', pg_temp.item('v_dev', 'p_any2'), 'quantity', 1)), '')$$)
     like '%motivo%');

select pg_temp.como(pg_temp.id('even'));
select pg_temp.check('D09 Even no puede devolver ni anular ventas de Any',
  pg_temp.error_de($$select public.return_sale_items(pg_temp.id('v_dev'),
     jsonb_build_array(jsonb_build_object('sale_item_id', pg_temp.item('v_dev', 'p_any2'), 'quantity', 1)), 'prueba')$$) like '42501%'
  and pg_temp.error_de($$select public.cancel_sale(pg_temp.id('v_dev'), 'prueba')$$) like '42501%');

select pg_temp.como(pg_temp.id('any'));
select pg_temp.guardar('r_dev2', pg_temp.valor($$select public.return_sale_items(pg_temp.id('v_dev'),
  jsonb_build_array(jsonb_build_object('sale_item_id', pg_temp.item('v_dev', 'p_any2'), 'quantity', 2),
                    jsonb_build_object('sale_item_id', pg_temp.item('v_dev', 'p_any1'), 'quantity', 1)),
  'Devolvió todo', 'transfer')::text$$));
select pg_temp.check('D10 Devolver el resto: venta "returned", total neto 0, reembolso 66, nada pendiente',
  exists (select 1 from public.sales_overview where id = pg_temp.id('v_dev') and sale_status = 'returned'
            and net_total = 0 and amount_paid = 0 and balance = 0 and returned_units = 4)
  and (pg_temp.v('r_dev2')::jsonb ->> 'refund_amount')::numeric = 66
  and pg_temp.stock('p_any2') = 4 and pg_temp.stock('p_any1') = 7 + 1, pg_temp.v('r_dev2'));
select pg_temp.check('D11 Venta devuelta: no admite otra devolución, anulación ni abonos',
  pg_temp.error_de($$select public.cancel_sale(pg_temp.id('v_dev'), 'prueba')$$) like '%ya está devuelta%'
  and pg_temp.error_de($$select public.register_payment(pg_temp.id('v_dev'), 1)$$) like '%devuelta%');

-- Anulación completa de la primera venta de Any (30, pagada).
select pg_temp.check('D12 Anular exige motivo',
  pg_temp.error_de($$select public.cancel_sale(pg_temp.id('v_any'), '  ')$$) like '%motivo%');
select pg_temp.guardar('st1', pg_temp.stock('p_any1')::text);
select pg_temp.guardar('st2', pg_temp.stock('p_any2')::text);
select pg_temp.guardar('r_anula', pg_temp.valor($$select public.cancel_sale(pg_temp.id('v_any'), 'Cliente desistió', 'cash')::text$$));
select pg_temp.check('D13 Anulación: venta "cancelled", stock repuesto (+2 y +1), reembolso 30, pagado 0',
  exists (select 1 from public.sales_overview where id = pg_temp.id('v_any') and sale_status = 'cancelled'
            and amount_paid = 0 and net_total = 0 and balance = 0)
  and pg_temp.stock('p_any1') = pg_temp.v('st1')::int + 2 and pg_temp.stock('p_any2') = pg_temp.v('st2')::int + 1
  and exists (select 1 from public.sale_payments where sale_id = pg_temp.id('v_any') and kind = 'refund' and amount = 30)
  and exists (select 1 from public.sale_returns where sale_id = pg_temp.id('v_any') and kind = 'cancellation'
                and reason = 'Cliente desistió' and created_by = auth.uid()),
  pg_temp.v('r_anula'));
select pg_temp.check('D14 La venta anulada conserva su detalle y sus abonos originales',
  (select count(*) from public.sale_items where sale_id = pg_temp.id('v_any')) = 2
  and (select count(*) from public.sale_payments where sale_id = pg_temp.id('v_any') and kind = 'payment') = 4);
select pg_temp.check('D15 Anular dos veces no devuelve stock otra vez',
  pg_temp.error_de($$select public.cancel_sale(pg_temp.id('v_any'), 'otra vez')$$) like '%ya está anulada%'
  and pg_temp.stock('p_any1') = pg_temp.v('st1')::int + 2);

-- Descuento proporcional: 2 bolsos a 50 = 100, descuento 10 → total 90.
select pg_temp.guardar('v_desc', pg_temp.valor($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_any1', 2)), 10, 0) ->> 'sale_id'$$));
select pg_temp.guardar('r_desc', pg_temp.valor($$select public.return_sale_items(pg_temp.id('v_desc'),
  jsonb_build_array(jsonb_build_object('sale_item_id', pg_temp.item('v_desc', 'p_any1'), 'quantity', 1)), 'Uno llegó fallado')::text$$));
select pg_temp.check('D16 Devolución con descuento: se devuelve 45 (proporcional), sin reembolso, saldo 45 pendiente',
  (pg_temp.v('r_desc')::jsonb ->> 'returned_amount')::numeric = 45
  and (pg_temp.v('r_desc')::jsonb ->> 'refund_amount')::numeric = 0
  and exists (select 1 from public.sales_overview where id = pg_temp.id('v_desc') and net_total = 45 and balance = 45
                and payment_status = 'pending'), pg_temp.v('r_desc'));
select pg_temp.guardar('r_legacy', pg_temp.valor($$select (public.return_sale(pg_temp.id('v_desc'), 'prueba compatibilidad')).sale_status$$));
select pg_temp.check('D17 La función antigua return_sale sigue funcionando y deja registro',
  pg_temp.v('r_legacy') = 'returned'
  and (select sum(returned_amount) from public.sale_returns where sale_id = pg_temp.id('v_desc')) = 90
  and (select count(*) from public.sale_returns where sale_id = pg_temp.id('v_desc')) = 2, pg_temp.v('r_legacy'));
select pg_temp.sin_sesion();
select pg_temp.check('D18 Los movimientos de cada producto suman exactamente su stock',
  not exists (
    select 1 from public.products p
    where p.id in (pg_temp.id('p_any1'), pg_temp.id('p_any2'), pg_temp.id('p_even'), pg_temp.id('p_even2'), pg_temp.id('p_dan'))
      and p.stock <> (select sum(case when m.movement_type in ('entry', 'return') then m.quantity
                                      when m.movement_type in ('exit', 'sale') then -m.quantity
                                      else m.new_stock - m.previous_stock end)
                      from public.inventory_movements m where m.product_id = p.id)));
select pg_temp.check('D19 La bitácora registró abonos y devoluciones',
  exists (select 1 from public.audit_logs where entity_type = 'sale_payments' and user_id = pg_temp.id('any'))
  and exists (select 1 from public.audit_logs where entity_type = 'sale_returns' and user_id = pg_temp.id('any')));

-- ===========================================================================
-- E. Cierre mensual con devolución parcial (Even, mes pasado)
-- ===========================================================================
select pg_temp.guardar('fecha_mp', ((date_trunc('month', now() at time zone 'America/Guayaquil') - interval '10 days')
                                     at time zone 'America/Guayaquil')::text);
select pg_temp.guardar('mp_cerrado', public.is_period_closed(pg_temp.id('even'),
  (pg_temp.v('fecha_mp')::timestamptz at time zone 'America/Guayaquil')::date)::text);
-- Lo que Even ya tenía ese mes (para que la prueba no dependa de datos reales).
select pg_temp.guardar('base_ventas', (select coalesce(sum(s.total - public.sale_returned_amount(s.id)), 0)::text
  from public.sales s where s.seller_id = pg_temp.id('even') and s.sale_status = 'completed'
    and date_trunc('month', s.sale_date at time zone 'America/Guayaquil')
        = date_trunc('month', pg_temp.v('fecha_mp')::timestamptz at time zone 'America/Guayaquil')));
select pg_temp.guardar('base_costo', (select coalesce(sum((si.quantity - coalesce((select sum(ri.quantity)
    from public.sale_return_items ri where ri.sale_item_id = si.id), 0)) * si.unit_cost), 0)::text
  from public.sale_items si join public.sales s on s.id = si.sale_id
  where s.seller_id = pg_temp.id('even') and s.sale_status = 'completed'
    and date_trunc('month', s.sale_date at time zone 'America/Guayaquil')
        = date_trunc('month', pg_temp.v('fecha_mp')::timestamptz at time zone 'America/Guayaquil')));

select pg_temp.como(pg_temp.id('even'));
select case when pg_temp.v('mp_cerrado') = 'true' then
  pg_temp.omitir('E01 Cierre con devolución parcial', 'el mes pasado de Even ya está cerrado')
else null end;
select case when pg_temp.v('mp_cerrado') = 'false' then pg_temp.guardar('v_mp', pg_temp.valor($$select pg_temp.vender(
  jsonb_build_array(pg_temp.linea('p_even2', 3)), 0, 60, 'cash', pg_temp.v('fecha_mp')::timestamptz) ->> 'sale_id'$$)) end;
select case when pg_temp.v('mp_cerrado') = 'false' then pg_temp.guardar('r_mp', pg_temp.valor($$select public.return_sale_items(pg_temp.id('v_mp'),
  jsonb_build_array(jsonb_build_object('sale_item_id', pg_temp.item('v_mp', 'p_even2'), 'quantity', 1)), 'Cambio de opinión')::text$$)) end;
select case when pg_temp.v('mp_cerrado') = 'false' then pg_temp.guardar('cierre', pg_temp.valor($$select (public.close_month(
  extract(year from pg_temp.v('fecha_mp')::timestamptz at time zone 'America/Guayaquil')::int,
  extract(month from pg_temp.v('fecha_mp')::timestamptz at time zone 'America/Guayaquil')::int)).id$$)) end;
select case when pg_temp.v('mp_cerrado') = 'false' then pg_temp.check(
  'E01 El cierre mensual resta la devolución parcial (3 collares a 20, se devuelve 1: ventas +40, costo +16)',
  exists (select 1 from public.monthly_closings where id = pg_temp.id('cierre')
            and total_sales = pg_temp.v('base_ventas')::numeric + 40
            and total_cost = pg_temp.v('base_costo')::numeric + 16),
  pg_temp.v('cierre') || ' / ' || coalesce(pg_temp.v('r_mp'), '')) end;
select case when pg_temp.v('mp_cerrado') = 'false' then pg_temp.check(
  'E02 Con el mes cerrado no se puede devolver ni anular esa venta',
  pg_temp.error_de($$select public.cancel_sale(pg_temp.id('v_mp'), 'prueba')$$) like '42501%cerrado%') end;

-- ===========================================================================
-- F. Público (sin sesión)
-- ===========================================================================
select pg_temp.como(null);
select pg_temp.check('F01 El público no ve ventas, pagos, devoluciones ni la vista de saldos',
  pg_temp.error_de($$select 1 from public.sales limit 1$$) like '42501%'
  and pg_temp.error_de($$select 1 from public.sale_payments limit 1$$) like '42501%'
  and pg_temp.error_de($$select 1 from public.sale_returns limit 1$$) like '42501%'
  and pg_temp.error_de($$select 1 from public.sales_overview limit 1$$) like '42501%');
select pg_temp.check('F02 El público no puede vender, abonar, devolver ni anular',
  pg_temp.error_de($$select pg_temp.vender(jsonb_build_array(pg_temp.linea('p_even', 1)))$$) like '42501%'
  and pg_temp.error_de($$select public.register_payment(pg_temp.id('v_dan'), 1)$$) like '42501%'
  and pg_temp.error_de($$select public.cancel_sale(pg_temp.id('v_dan'), 'prueba')$$) like '42501%');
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
