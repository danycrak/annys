-- =============================================================================
-- ANNYS · Pruebas de la Fase 6 (productos, fotografías e inventario)
-- =============================================================================
-- Cómo usarlo: pega TODO este archivo en Supabase → SQL Editor → Run.
-- · Usa los perfiles reales de Daniel, Any y Even. Todo lo que crea (productos,
--   movimientos y fotos de prueba) se DESHACE al terminar: no deja datos.
--   Las fotos son solo filas; no sube archivos a Storage.
-- · Resultado: la fila 0 es el resumen; después cada prueba con ok = true o false.
-- · Requiere haber aplicado supabase/auditoria/04_aplicar_fase6_productos.sql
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
create function pg_temp.ruta(p_seller text, p_prod text, p_archivo text) returns text language sql stable as $$
  select pg_temp.v(p_seller) || '/' || pg_temp.v(p_prod) || '/' || p_archivo
$$;
grant execute on function pg_temp.id(text), pg_temp.v(text), pg_temp.guardar(text, text),
  pg_temp.ruta(text, text, text) to public;

-- ===========================================================================
-- A. Estructura (como postgres)
-- ===========================================================================
select pg_temp.check('A01 El público no lee products ni product_images directamente (P6-01)',
  not has_table_privilege('anon', 'public.products', 'SELECT')
  and not has_table_privilege('anon', 'public.product_images', 'SELECT')
  and has_table_privilege('anon', 'public.catalog_products', 'SELECT'));
select pg_temp.check('A02 inventory_movements.created_by existe con su trigger (P6-02)',
  exists (select 1 from information_schema.columns where table_schema = 'public'
            and table_name = 'inventory_movements' and column_name = 'created_by')
  and exists (select 1 from pg_trigger where tgname = 'inventory_movements_set_created_by'));
select pg_temp.check('A03 Trigger de rutas y máximo de fotos (P6-03)',
  exists (select 1 from pg_trigger where tgname = 'product_images_check'));
select pg_temp.check('A04 Funciones de fotos solo para usuarios con sesión (P6-04)',
  has_function_privilege('authenticated', 'public.set_primary_product_image(uuid)', 'EXECUTE')
  and not has_function_privilege('anon', 'public.set_primary_product_image(uuid)', 'EXECUTE')
  and has_function_privilege('authenticated', 'public.reorder_product_images(uuid, uuid[])', 'EXECUTE')
  and not has_function_privilege('anon', 'public.adjust_inventory(uuid, text, integer, text)', 'EXECUTE'));
select pg_temp.check('A05 Restricciones de nombre y descripción del producto (P6-06)',
  (select count(*) from pg_constraint where conrelid = 'public.products'::regclass
     and conname in ('products_name_format_check', 'products_description_length_check')) = 2);
select pg_temp.check('A06 Nadie de la app puede editar ni borrar movimientos ni borrar productos',
  not has_table_privilege('authenticated', 'public.inventory_movements', 'UPDATE')
  and not has_table_privilege('authenticated', 'public.inventory_movements', 'DELETE')
  and not has_table_privilege('authenticated', 'public.products', 'DELETE'));
select pg_temp.check('A07 Existen las 3 cuentas (Daniel admin, Any y Even vendedoras)',
  (select count(*) from public.profiles where id = pg_temp.id('daniel') and role = 'admin' and active) = 1
  and (select count(*) from public.profiles where id in (pg_temp.id('any'), pg_temp.id('even')) and role = 'seller' and active) = 2);

-- ===========================================================================
-- B. Registrar y editar productos
-- ===========================================================================
select pg_temp.como(pg_temp.id('even'));
select pg_temp.guardar('p_even', pg_temp.valor($$insert into public.products (seller_id, name, cost_price, sale_price, stock, minimum_stock)
  values (auth.uid(), 'PRUEBA F6 Anillo Even', 6, 15, 4, 1) returning id$$));
select pg_temp.como(pg_temp.id('any'));
select pg_temp.guardar('p_any', pg_temp.valor($$insert into public.products (seller_id, name, description, cost_price, sale_price, stock, minimum_stock)
  values (auth.uid(), 'PRUEBA F6 Bolso Any', 'Bolso de prueba', 10, 25, 5, 2) returning id$$));
select pg_temp.check('B01 Any y Even registran productos propios', pg_temp.id('p_any') is not null and pg_temp.id('p_even') is not null,
  pg_temp.v('p_any') || ' / ' || pg_temp.v('p_even'));
select pg_temp.check('B02 Stock inicial registrado como movimiento, con Any como responsable',
  exists (select 1 from public.inventory_movements where product_id = pg_temp.id('p_any') and movement_type = 'entry'
            and quantity = 5 and previous_stock = 0 and new_stock = 5 and created_by = pg_temp.id('any')));
select pg_temp.check('B03 Any no puede registrar un producto a nombre de Even',
  pg_temp.error_de($$insert into public.products (seller_id, name, sale_price) values (pg_temp.id('even'), 'PRUEBA ajeno', 1)$$) like '42501%');
select pg_temp.check('B04 Any no puede cambiar el dueño de su producto',
  pg_temp.error_de($$update public.products set seller_id = pg_temp.id('even') where id = pg_temp.id('p_any')$$) like '42501%');
select pg_temp.check('B05 Any no puede editar el producto de Even (0 filas)',
  pg_temp.valor($$with u as (update public.products set name = 'Hack' where id = pg_temp.id('p_even') returning 1) select count(*) from u$$) = '0');
select pg_temp.check('B06 Any no ve el producto de Even',
  not exists (select 1 from public.products where id = pg_temp.id('p_even')));
select pg_temp.check('B07 Any edita nombre, precio, costo, mínimo y estado de su producto',
  pg_temp.error_de($$update public.products set name = 'PRUEBA F6 Bolso Any editado', sale_price = 27, cost_price = 11,
     minimum_stock = 3, active = false where id = pg_temp.id('p_any')$$) is null);
select pg_temp.check('B08 Any no puede editar el stock directamente',
  pg_temp.error_de($$update public.products set stock = 100 where id = pg_temp.id('p_any')$$) like '42501%');
select pg_temp.check('B09 Nombre en blanco o de 1 carácter rechazado',
  pg_temp.error_de($$update public.products set name = '  ' where id = pg_temp.id('p_any')$$) like '23514%'
  and pg_temp.error_de($$update public.products set name = 'X' where id = pg_temp.id('p_any')$$) like '23514%');
select pg_temp.check('B10 Descripción de más de 2000 caracteres rechazada',
  pg_temp.error_de($$update public.products set description = repeat('d', 2001) where id = pg_temp.id('p_any')$$) like '23514%');
select pg_temp.check('B11 Precio o stock inicial negativos rechazados',
  pg_temp.error_de($$insert into public.products (seller_id, name, sale_price) values (auth.uid(), 'PRUEBA neg', -1)$$) like '23514%'
  and pg_temp.error_de($$insert into public.products (seller_id, name, sale_price, stock) values (auth.uid(), 'PRUEBA neg', 1, -3)$$) like '23514%');
select pg_temp.check('B12 Nadie puede borrar productos',
  pg_temp.error_de($$delete from public.products where id = pg_temp.id('p_any')$$) like '42501%');

-- ===========================================================================
-- C. Inventario (Any)
-- ===========================================================================
select pg_temp.check('C01 Entrada de mercancía sin motivo (opcional): +3',
  pg_temp.valor($$select (public.adjust_inventory(pg_temp.id('p_any'), 'entry', 3)).new_stock$$) = '8');
select pg_temp.check('C02 Salida sin motivo rechazada',
  pg_temp.error_de($$select public.adjust_inventory(pg_temp.id('p_any'), 'exit', 1)$$) like '%motivo%');
select pg_temp.check('C03 Salida con motivo: -2',
  pg_temp.valor($$select (public.adjust_inventory(pg_temp.id('p_any'), 'exit', 2, 'Producto dañado')).new_stock$$) = '6');
select pg_temp.check('C04 Salida mayor que el stock rechazada',
  pg_temp.error_de($$select public.adjust_inventory(pg_temp.id('p_any'), 'exit', 7, 'Prueba')$$) like '%Stock insuficiente%');
select pg_temp.check('C05 Corrección por conteo sin motivo rechazada',
  pg_temp.error_de($$select public.adjust_inventory(pg_temp.id('p_any'), 'adjustment', 4)$$) like '%motivo%');
select pg_temp.check('C06 Corrección por conteo (ajuste negativo): stock contado 4',
  pg_temp.valor($$select (public.adjust_inventory(pg_temp.id('p_any'), 'adjustment', 4, 'Conteo físico')).quantity$$) = '2');
select pg_temp.check('C07 Corrección por conteo (ajuste positivo): stock contado 9',
  pg_temp.valor($$select (public.adjust_inventory(pg_temp.id('p_any'), 'adjustment', 9, 'Encontré mercadería')).new_stock$$) = '9');
select pg_temp.check('C08 Cantidad negativa o cero rechazada',
  pg_temp.error_de($$select public.adjust_inventory(pg_temp.id('p_any'), 'entry', -1)$$) is not null
  and pg_temp.error_de($$select public.adjust_inventory(pg_temp.id('p_any'), 'entry', 0)$$) is not null);
select pg_temp.check('C09 Stock final y movimientos cuadran (5 → 8 → 6 → 4 → 9)',
  (select stock from public.products where id = pg_temp.id('p_any')) = 9
  and (select string_agg(previous_stock || '>' || new_stock, ',' order by previous_stock || '>' || new_stock)
         from public.inventory_movements where product_id = pg_temp.id('p_any')) = '0>5,4>9,5>8,6>4,8>6');
select pg_temp.check('C10 Cada movimiento de Any guarda a Any como responsable y el motivo',
  not exists (select 1 from public.inventory_movements where product_id = pg_temp.id('p_any')
                and (created_by is distinct from pg_temp.id('any')
                     or (movement_type in ('exit', 'adjustment') and description is null))));
select pg_temp.check('C11 Any no puede mover el inventario de Even',
  pg_temp.error_de($$select public.adjust_inventory(pg_temp.id('p_even'), 'entry', 1)$$) like '42501%');
select pg_temp.check('C12 Any no ve los movimientos de Even',
  not exists (select 1 from public.inventory_movements where product_id = pg_temp.id('p_even')));
select pg_temp.check('C13 Any no puede editar ni borrar movimientos',
  pg_temp.error_de($$update public.inventory_movements set quantity = 1 where product_id = pg_temp.id('p_any')$$) like '42501%'
  and pg_temp.error_de($$delete from public.inventory_movements where product_id = pg_temp.id('p_any')$$) like '42501%');
select pg_temp.check('C14 Any no puede insertar movimientos a mano',
  pg_temp.error_de($$insert into public.inventory_movements (product_id, seller_id, movement_type, quantity, previous_stock, new_stock)
    values (pg_temp.id('p_any'), auth.uid(), 'entry', 1, 9, 10)$$) like '42501%');

-- ===========================================================================
-- D. Daniel (admin)
-- ===========================================================================
select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.guardar('m_dan', pg_temp.valor($$select (public.adjust_inventory(pg_temp.id('p_even'), 'entry', 2, 'Reposición')).id$$));
select pg_temp.check('D01 Daniel mueve el inventario de Even: dueño Even, responsable Daniel',
  exists (select 1 from public.inventory_movements where id = pg_temp.id('m_dan')
            and seller_id = pg_temp.id('even') and created_by = pg_temp.id('daniel')), pg_temp.v('m_dan'));
select pg_temp.check('D02 Daniel ve los productos y movimientos de todos',
  exists (select 1 from public.products where id = pg_temp.id('p_any'))
  and exists (select 1 from public.products where id = pg_temp.id('p_even'))
  and exists (select 1 from public.inventory_movements where product_id = pg_temp.id('p_any'))
  and exists (select 1 from public.inventory_movements where product_id = pg_temp.id('p_even')));
select pg_temp.guardar('p_dan_even', pg_temp.valor($$insert into public.products (seller_id, name, sale_price, stock)
  values (pg_temp.id('even'), 'PRUEBA F6 creado por Daniel', 9, 1) returning id$$));
select pg_temp.check('D03 Daniel crea un producto a nombre de Even; el stock inicial lo registra Daniel',
  exists (select 1 from public.inventory_movements where product_id = pg_temp.id('p_dan_even') and created_by = pg_temp.id('daniel')));
select pg_temp.check('D04 Daniel edita el producto de Any',
  pg_temp.valor($$with u as (update public.products set featured = true where id = pg_temp.id('p_any') returning 1) select count(*) from u$$) = '1');

-- ===========================================================================
-- E. Fotos
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.guardar('f1', pg_temp.valor($$insert into public.product_images (product_id, storage_path, is_primary, sort_order)
  values (pg_temp.id('p_any'), pg_temp.ruta('any', 'p_any', 'a.webp'), true, 1) returning id$$));
select pg_temp.guardar('f2', pg_temp.valor($$insert into public.product_images (product_id, storage_path, sort_order)
  values (pg_temp.id('p_any'), pg_temp.ruta('any', 'p_any', 'b.webp'), 2) returning id$$));
select pg_temp.check('E01 Any registra fotos de su producto', pg_temp.id('f1') is not null and pg_temp.id('f2') is not null,
  pg_temp.v('f1') || ' / ' || pg_temp.v('f2'));
select pg_temp.check('E02 Foto con ruta de otro vendedor rechazada (P6-03)',
  pg_temp.error_de($$insert into public.product_images (product_id, storage_path)
    values (pg_temp.id('p_any'), pg_temp.ruta('even', 'p_any', 'x.webp'))$$) like '23514%');
select pg_temp.check('E03 Foto con ruta de otro producto o subcarpeta rechazada',
  pg_temp.error_de($$insert into public.product_images (product_id, storage_path)
    values (pg_temp.id('p_any'), pg_temp.ruta('any', 'p_even', 'x.webp'))$$) like '23514%'
  and pg_temp.error_de($$insert into public.product_images (product_id, storage_path)
    values (pg_temp.id('p_any'), pg_temp.ruta('any', 'p_any', 'a/b.webp'))$$) like '23514%');
select pg_temp.check('E04 Any no puede poner fotos en el producto de Even',
  pg_temp.error_de($$insert into public.product_images (product_id, storage_path)
    values (pg_temp.id('p_even'), pg_temp.ruta('even', 'p_even', 'x.webp'))$$) is not null);
select pg_temp.check('E05 Cambiar la foto principal en un paso (P6-04)',
  pg_temp.error_de($$select public.set_primary_product_image(pg_temp.id('f2'))$$) is null);
select pg_temp.check('E06 Queda una sola principal y es la nueva',
  (select string_agg(id::text, ',') from public.product_images where product_id = pg_temp.id('p_any') and is_primary) = pg_temp.v('f2'));
select pg_temp.guardar('e_e07', pg_temp.error_de($$select public.reorder_product_images(pg_temp.id('p_any'), array[pg_temp.id('f2'), pg_temp.id('f1')])$$));
select pg_temp.check('E07 Reordenar las fotos',
  pg_temp.v('e_e07') is null
  and (select sort_order from public.product_images where id = pg_temp.id('f2')) = 1
  and (select sort_order from public.product_images where id = pg_temp.id('f1')) = 2);
select pg_temp.check('E08 Reordenar con una lista incompleta rechazado',
  pg_temp.error_de($$select public.reorder_product_images(pg_temp.id('p_any'), array[pg_temp.id('f1')])$$) like '23514%');
do $$ begin
  for i in 3..8 loop
    insert into public.product_images (product_id, storage_path, sort_order)
    values (pg_temp.id('p_any'), pg_temp.ruta('any', 'p_any', i || '.webp'), i);
  end loop;
end $$;
select pg_temp.check('E09 Máximo 8 fotos por producto',
  (select count(*) from public.product_images where product_id = pg_temp.id('p_any')) = 8
  and pg_temp.error_de($$insert into public.product_images (product_id, storage_path)
    values (pg_temp.id('p_any'), pg_temp.ruta('any', 'p_any', '9.webp'))$$) like '23514%');
select pg_temp.check('E10 Any elimina una foto de su producto',
  pg_temp.valor($$with d as (delete from public.product_images where id = pg_temp.id('f1') returning 1) select count(*) from d$$) = '1');
select pg_temp.como(pg_temp.id('even'));
select pg_temp.check('E11 Even no puede cambiar la principal ni borrar fotos de Any',
  pg_temp.error_de($$select public.set_primary_product_image(pg_temp.id('f2'))$$) like '42501%'
  and pg_temp.valor($$with d as (delete from public.product_images where product_id = pg_temp.id('p_any') returning 1) select count(*) from d$$) = '0');

-- ===========================================================================
-- F. Público
-- ===========================================================================
select pg_temp.como(null);
select pg_temp.check('F01 El público no puede leer la tabla products (ni el stock exacto)',
  pg_temp.error_de($$select stock from public.products limit 1$$) like '42501%'
  and pg_temp.error_de($$select storage_path from public.product_images limit 1$$) like '42501%');
select pg_temp.check('F02 El catálogo público no tiene columnas de costo ni stock',
  not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'catalog_products'
                and column_name in ('cost_price', 'stock', 'minimum_stock')));
select pg_temp.check('F03 El producto inactivo de Any no sale en el catálogo; el activo de Even sí',
  not exists (select 1 from public.catalog_products where id = pg_temp.id('p_any'))
  and exists (select 1 from public.catalog_products where id = pg_temp.id('p_even') and in_stock));
select pg_temp.check('F04 El público no puede mover inventario',
  pg_temp.error_de($$select public.adjust_inventory(pg_temp.id('p_even'), 'entry', 1)$$) like '42501%');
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
