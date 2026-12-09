-- =============================================================================
-- ANNYS · Pruebas de la Fase 5 (categorías dinámicas)
-- =============================================================================
-- Cómo usarlo: pega TODO este archivo en Supabase → SQL Editor → Run.
-- · Usa los perfiles reales de Daniel, Any y Even. Todo lo que crea (una categoría,
--   un producto y una venta de prueba) se DESHACE al terminar: no deja datos.
-- · Resultado: la fila 0 es el resumen; después cada prueba con ok = true o false.
--   Las que fallan aparecen primero.
-- · Requiere haber aplicado supabase/migrations/20261207120000_categorias_fase5.sql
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

-- ===========================================================================
-- A. Estructura (como postgres)
-- ===========================================================================
select pg_temp.check('A01 Las 3 restricciones de formato existen y están validadas',
  (select count(*) from pg_constraint where conrelid = 'public.categories'::regclass and convalidated
     and conname in ('categories_name_format_check', 'categories_description_length_check', 'categories_icon_format_check')) = 3);
select pg_temp.check('A02 Existe la política de lectura de categorías propias (P5-02)',
  exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'categories'
            and policyname = 'categories_seller_read_own_used' and cmd = 'SELECT'));
select pg_temp.check('A03 Existe el trigger que impide categorías inactivas en productos (P5-03)',
  exists (select 1 from pg_trigger where tgname = 'products_category_must_be_active' and not tgisinternal));
select pg_temp.check('A04 Nadie de la app (anon ni authenticated) tiene permiso DELETE sobre categories',
  not has_table_privilege('anon', 'public.categories', 'DELETE')
  and not has_table_privilege('authenticated', 'public.categories', 'DELETE'));
select pg_temp.check('A05 products.category_id tiene ON DELETE RESTRICT',
  (select confdeltype from pg_constraint where conname = 'products_category_id_fkey') = 'r');
select pg_temp.check('A06 Las categorías actuales cumplen el formato',
  not exists (select 1 from public.categories where name <> btrim(name) or name ~ '\s{2,}' or char_length(name) not between 2 and 60));
select pg_temp.check('A07 Existen las 3 cuentas (Daniel admin, Any y Even vendedoras)',
  (select count(*) from public.profiles where id = pg_temp.id('daniel') and role = 'admin') = 1
  and (select count(*) from public.profiles where id in (pg_temp.id('any'), pg_temp.id('even')) and role = 'seller') = 2);

-- ===========================================================================
-- B. Daniel (admin) administra categorías
-- ===========================================================================
select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.guardar('cat', pg_temp.valor($$insert into public.categories (name, description, icon)
  values ('PRUEBA Fase 5', 'Categoría de prueba', 'sparkles') returning id$$));
select pg_temp.check('B01 Daniel crea una categoría', pg_temp.id('cat') is not null, pg_temp.v('cat'));
select pg_temp.guardar('e_b02', pg_temp.error_de($$update public.categories set name = 'PRUEBA Fase 5 editada', description = 'Editada' where id = pg_temp.id('cat')$$));
select pg_temp.check('B02 Daniel edita la categoría',
  pg_temp.v('e_b02') is null and (select name from public.categories where id = pg_temp.id('cat')) = 'PRUEBA Fase 5 editada', pg_temp.v('e_b02'));
select pg_temp.check('B03 Nombre vacío (solo espacios) rechazado',
  pg_temp.error_de($$insert into public.categories (name) values ('   ')$$) like '23514%');
select pg_temp.check('B04 Nombre con espacios al inicio o dobles rechazado',
  pg_temp.error_de($$insert into public.categories (name) values (' Hogar')$$) like '23514%'
  and pg_temp.error_de($$insert into public.categories (name) values ('Hogar  y deco')$$) like '23514%');
select pg_temp.check('B05 Nombre de 1 o de 61 caracteres rechazado',
  pg_temp.error_de($$insert into public.categories (name) values ('X')$$) like '23514%'
  and pg_temp.error_de($$insert into public.categories (name) values (repeat('a', 61))$$) like '23514%');
select pg_temp.check('B06 Nombre duplicado con otras mayúsculas rechazado',
  pg_temp.error_de($$insert into public.categories (name) values ('prueba fase 5 EDITADA')$$) like '23505%');
select pg_temp.check('B07 Descripción de más de 300 caracteres rechazada',
  pg_temp.error_de($$update public.categories set description = repeat('d', 301) where id = pg_temp.id('cat')$$) like '23514%');
select pg_temp.check('B08 Icono con formato inválido rechazado',
  pg_temp.error_de($$update public.categories set icon = 'Icono Raro' where id = pg_temp.id('cat')$$) like '23514%');

-- Producto de Any en la categoría de prueba, con una venta (historial)
select pg_temp.como(pg_temp.id('any'));
select pg_temp.guardar('prod', pg_temp.valor($$insert into public.products (seller_id, category_id, name, cost_price, sale_price, stock)
  values (auth.uid(), pg_temp.id('cat'), 'PRUEBA producto F5', 4, 10, 5) returning id$$));
select pg_temp.guardar('venta', pg_temp.valor($$select public.create_sale(gen_random_uuid(),
  jsonb_build_array(jsonb_build_object('product_id', pg_temp.id('prod'), 'quantity', 1)), 'Cliente F5') ->> 'sale_id'$$));
select pg_temp.check('B09 Any crea un producto en la categoría y registra una venta',
  pg_temp.id('prod') is not null and pg_temp.id('venta') is not null, pg_temp.v('prod') || ' / ' || pg_temp.v('venta'));

select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.guardar('e_b10', pg_temp.error_de($$update public.categories set active = false where id = pg_temp.id('cat')$$));
select pg_temp.check('B10 Daniel desactiva la categoría',
  pg_temp.v('e_b10') is null and (select active from public.categories where id = pg_temp.id('cat')) = false, pg_temp.v('e_b10'));
select pg_temp.check('B11 Daniel sigue viendo la categoría inactiva',
  exists (select 1 from public.categories where id = pg_temp.id('cat')));
select pg_temp.check('B12 Daniel no puede borrar físicamente la categoría',
  pg_temp.error_de($$delete from public.categories where id = pg_temp.id('cat')$$) like '42501%');

-- ===========================================================================
-- C. Integridad al desactivar
-- ===========================================================================
select pg_temp.sin_sesion();
select pg_temp.check('C01 El producto sigue existiendo con su categoría',
  (select category_id from public.products where id = pg_temp.id('prod')) = pg_temp.id('cat'));
select pg_temp.check('C02 La venta y su detalle siguen intactos',
  exists (select 1 from public.sales where id = pg_temp.id('venta'))
  and exists (select 1 from public.sale_items where sale_id = pg_temp.id('venta') and product_id = pg_temp.id('prod')));
select pg_temp.check('C03 Los movimientos de inventario del producto siguen intactos',
  (select count(*) from public.inventory_movements where product_id = pg_temp.id('prod')) >= 2);
select pg_temp.check('C04 Ni siquiera postgres puede borrar la categoría con productos (ON DELETE RESTRICT)',
  pg_temp.error_de($$delete from public.categories where id = pg_temp.id('cat')$$) like '23503%');

-- ===========================================================================
-- D. Vendedoras
-- ===========================================================================
select pg_temp.como(pg_temp.id('any'));
select pg_temp.check('D01 Any ve las categorías activas',
  (select count(*) from public.categories where active) > 0);
select pg_temp.check('D02 Any ve la categoría inactiva que usa su producto (P5-02)',
  (select name from public.categories where id = pg_temp.id('cat')) = 'PRUEBA Fase 5 editada');
select pg_temp.check('D03 Any no ve otras categorías inactivas',
  not exists (select 1 from public.categories c where not c.active
                and not exists (select 1 from public.products p where p.category_id = c.id and p.seller_id = auth.uid())));
select pg_temp.check('D04 Any no puede crear categorías',
  pg_temp.error_de($$insert into public.categories (name) values ('PRUEBA de Any')$$) like '42501%');
select pg_temp.check('D05 Any no puede editar ni reactivar una categoría (0 filas)',
  pg_temp.valor($$with u as (update public.categories set active = true, name = 'Hackeada' where id = pg_temp.id('cat') returning 1)
                  select count(*) from u$$) = '0');
select pg_temp.check('D06 Any no puede borrar categorías',
  pg_temp.error_de($$delete from public.categories where id = pg_temp.id('cat')$$) like '42501%');
select pg_temp.check('D07 Any no puede crear un producto en una categoría inactiva (P5-03)',
  pg_temp.error_de($$insert into public.products (seller_id, category_id, name, cost_price, sale_price, stock)
    values (auth.uid(), pg_temp.id('cat'), 'PRUEBA nuevo', 1, 2, 0)$$) like '23514%');
select pg_temp.check('D08 Any puede editar otros datos de su producto sin cambiar la categoría inactiva',
  pg_temp.error_de($$update public.products set sale_price = 11 where id = pg_temp.id('prod')$$) is null);
select pg_temp.check('D09 Any puede pasar su producto a una categoría activa',
  pg_temp.error_de($$update public.products set category_id = (select id from public.categories where active order by name limit 1)
                     where id = pg_temp.id('prod')$$) is null);
select pg_temp.check('D10 Any no puede volver a ponerle la categoría inactiva',
  pg_temp.error_de($$update public.products set category_id = pg_temp.id('cat') where id = pg_temp.id('prod')$$) like '23514%');
select pg_temp.como(pg_temp.id('even'));
select pg_temp.check('D11 Even ve las categorías activas y no la inactiva de prueba',
  (select count(*) from public.categories where active) > 0
  and not exists (select 1 from public.categories where id = pg_temp.id('cat')));
select pg_temp.check('D12 Even no puede editar categorías (0 filas)',
  pg_temp.valor($$with u as (update public.categories set description = 'x' returning 1) select count(*) from u$$) = '0');

-- ===========================================================================
-- E. Cliente público
-- ===========================================================================
select pg_temp.como(null);
select pg_temp.check('E01 El público ve las categorías activas',
  (select count(*) from public.categories) > 0 and not exists (select 1 from public.categories where not active));
select pg_temp.check('E02 El público no ve la categoría inactiva',
  not exists (select 1 from public.categories where id = pg_temp.id('cat')));
select pg_temp.check('E03 El público no puede crear categorías',
  pg_temp.error_de($$insert into public.categories (name) values ('PRUEBA pública')$$) like '42501%');

-- ===========================================================================
-- F. Reactivar
-- ===========================================================================
select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.check('F01 Daniel reactiva la categoría',
  pg_temp.error_de($$update public.categories set active = true where id = pg_temp.id('cat')$$) is null);
select pg_temp.como(null);
select pg_temp.check('F02 Reactivada, el público vuelve a verla',
  exists (select 1 from public.categories where id = pg_temp.id('cat')));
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
