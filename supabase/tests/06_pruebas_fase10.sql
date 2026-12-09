-- =============================================================================
-- ANNYS · Pruebas de la Fase 10 (ANNYS AI: permisos, cuotas e historial)
-- =============================================================================
-- Cómo usarlo: pega TODO este archivo en Supabase → SQL Editor → Run.
-- · Usa los perfiles reales de Daniel, Any y Even. Todo lo que crea (pedidos,
--   análisis de prueba, cambios de límites) se DESHACE al terminar: no deja datos.
-- · No llama a ningún proveedor de IA ni gasta dinero.
-- · Resultado: la fila 0 es el resumen; después cada prueba con ok = true o false.
-- · Requiere haber aplicado 07_aplicar_fase9_reportes.sql y 08_aplicar_fase10_ia.sql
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

-- Simula a la Edge Function (clave secreta = rol service_role).
create function pg_temp.como_servidor()
returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  perform set_config('request.jwt.claim.sub', '', true);
  execute 'set local role service_role';
end;
$$;
grant execute on function pg_temp.como_servidor() to public;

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

-- ---------------------------------------------------------------- A. Estructura y permisos
select pg_temp.check('A01 Tablas ai_settings y ai_requests con RLS activa',
  (select bool_and(relrowsecurity) from pg_class where oid in ('public.ai_settings'::regclass, 'public.ai_requests'::regclass)));
select pg_temp.check('A02 La app no puede insertar ni borrar análisis ni consumos',
  not has_table_privilege('authenticated', 'public.ai_insights', 'insert')
  and not has_table_privilege('authenticated', 'public.ai_insights', 'delete')
  and not has_table_privilege('authenticated', 'public.ai_requests', 'insert')
  and not has_table_privilege('authenticated', 'public.ai_requests', 'update')
  and not has_table_privilege('anon', 'public.ai_insights', 'select'));
select pg_temp.check('A03 En ai_insights solo se pueden cambiar is_read e is_dismissed',
  has_column_privilege('authenticated', 'public.ai_insights', 'is_read', 'update')
  and has_column_privilege('authenticated', 'public.ai_insights', 'is_dismissed', 'update')
  and not has_column_privilege('authenticated', 'public.ai_insights', 'description', 'update')
  and not has_column_privilege('authenticated', 'public.ai_insights', 'seller_id', 'update'));
select pg_temp.check('A04 Funciones de servidor cerradas a la app y abiertas solo al servidor',
  not has_function_privilege('authenticated', 'public.ai_begin_request(uuid, text, uuid, date, date, text, text)', 'execute')
  and not has_function_privilege('anon', 'public.ai_begin_request(uuid, text, uuid, date, date, text, text)', 'execute')
  and not has_function_privilege('authenticated', 'public.ai_finish_request(uuid, text, integer, integer, integer, numeric, text)', 'execute')
  and not has_function_privilege('authenticated', 'public.ai_save_insights(uuid, jsonb, text)', 'execute')
  and has_function_privilege('service_role', 'public.ai_begin_request(uuid, text, uuid, date, date, text, text)', 'execute')
  and has_function_privilege('service_role', 'public.ai_save_insights(uuid, jsonb, text)', 'execute'));
select pg_temp.check('A05 ai_usage_today: sí con sesión, no para el público',
  has_function_privilege('authenticated', 'public.ai_usage_today()', 'execute')
  and not has_function_privilege('anon', 'public.ai_usage_today()', 'execute'));

-- Límites amplios durante la prueba (se revierte al final).
update public.ai_settings set enabled = true, monthly_budget_usd = 1000, seller_analysis_per_day = 100,
  seller_chat_per_day = 500, admin_analysis_per_day = 100, admin_chat_per_day = 500 where id = 1;

-- ---------------------------------------------------------------- B. Servidor: pedidos y cuotas
select pg_temp.como_servidor();
select pg_temp.check('B01 Un vendedor no puede analizar a otro (Any → Even)',
  pg_temp.error_de(format($$select public.ai_begin_request(%L, 'analysis', %L, null, null, 'openai', 'gpt-6-luna')$$,
    pg_temp.id('any'), pg_temp.id('even'))) like '42501%');
select pg_temp.check('B02 Un vendedor no puede pedir el consolidado (alcance nulo)',
  pg_temp.error_de(format($$select public.ai_begin_request(%L, 'analysis', null, null, null, 'openai', 'gpt-6-luna')$$,
    pg_temp.id('any'))) like '42501%');
select pg_temp.guardar('req_any', pg_temp.valor(format(
  $$select public.ai_begin_request(%L, 'analysis', %L, '2021-01-01', '2021-01-31', 'openai', 'gpt-6-luna')$$,
  pg_temp.id('any'), pg_temp.id('any'))));
select pg_temp.check('B03 Any puede pedir su análisis', pg_temp.id('req_any') is not null, pg_temp.v('req_any'));
select pg_temp.check('B04 Un segundo pedido mientras el primero está en curso se rechaza (AI002)',
  pg_temp.error_de(format($$select public.ai_begin_request(%L, 'chat', %L, null, null, 'openai', 'gpt-6-luna')$$,
    pg_temp.id('any'), pg_temp.id('any'))) like 'AI002%');
select pg_temp.guardar('e', coalesce(pg_temp.error_de(format($$select public.ai_finish_request(%L, 'ok', 1200, 0, 300, 0.00027, null)$$, pg_temp.id('req_any'))), 'sin error'));
select pg_temp.check('B05 Se cierra el pedido con su consumo',
  pg_temp.v('e') = 'sin error'
  and (select status = 'ok' and input_tokens = 1200 and output_tokens = 300 from public.ai_requests where id = pg_temp.id('req_any')));
select pg_temp.check('B06 Un pedido cerrado no se puede volver a cerrar',
  pg_temp.error_de(format($$select public.ai_finish_request(%L, 'error', 0, 0, 0, 0, 'x')$$, pg_temp.id('req_any'))) like 'P0002%');
select pg_temp.check('B07 Se guardan los resultados del análisis',
  pg_temp.valor(format($$select public.ai_save_insights(%L, %L::jsonb, 'prueba')$$, pg_temp.id('req_any'),
    '[{"insight_type":"summary","title":"Resumen de prueba","description":"Texto de prueba"},
      {"insight_type":"recommendation","title":"Recomendación de prueba","description":"Hacer algo","priority":"high"}]')) = '2');
select pg_temp.check('B08 Los resultados quedan con alcance, periodo, modelo y vencimiento a 90 días',
  (select bool_and(seller_id = pg_temp.id('any') and scope = 'seller' and period_from = '2021-01-01' and model = 'gpt-6-luna'
                   and requested_by = pg_temp.id('any') and expires_at > now() + interval '89 days')
     from public.ai_insights where request_id = pg_temp.id('req_any')));
select pg_temp.check('B09 No se pueden guardar dos veces los resultados del mismo análisis',
  pg_temp.error_de(format($$select public.ai_save_insights(%L, '[{"insight_type":"summary","title":"Otra vez","description":"x"}]', 'prueba')$$,
    pg_temp.id('req_any'))) like '23505%');
select pg_temp.check('B10 Un tipo de análisis fuera de la lista se rechaza',
  pg_temp.error_de(format($$select public.ai_save_insights(%L, '[{"insight_type":"borrar_todo","title":"Malo","description":"x"}]', 'prueba')$$,
    pg_temp.valor(format($$select public.ai_begin_request(%L, 'analysis', %L, null, null, 'openai', 'm')$$, pg_temp.id('even'), pg_temp.id('even'))))) is not null);
-- Pedido de Even cerrado y con un análisis, para las pruebas de RLS.
update public.ai_requests set status = 'ok', finished_at = now() where user_id = pg_temp.id('even') and status = 'pending';
select pg_temp.guardar('req_even', (select id::text from public.ai_requests where user_id = pg_temp.id('even') order by created_at desc limit 1));
select public.ai_save_insights(pg_temp.id('req_even'), '[{"insight_type":"summary","title":"Resumen de Even","description":"Solo para Even"}]', 'prueba');
select pg_temp.guardar('ins_even', (select id::text from public.ai_insights where request_id = pg_temp.id('req_even') limit 1));
select pg_temp.guardar('ins_any', (select id::text from public.ai_insights where request_id = pg_temp.id('req_any') limit 1));
select pg_temp.guardar('req_dan', pg_temp.valor(format(
  $$select public.ai_begin_request(%L, 'analysis', null, null, null, 'openai', 'gpt-6-luna')$$, pg_temp.id('daniel'))));
select pg_temp.check('B11 El administrador sí puede pedir el consolidado', pg_temp.id('req_dan') is not null, pg_temp.v('req_dan'));
update public.ai_requests set status = 'ok' where id = pg_temp.id('req_dan');
select pg_temp.guardar('e', pg_temp.valor(format($$select public.ai_save_insights(%L, '[{"insight_type":"summary","title":"Toda la tienda","description":"x"}]', 'prueba')$$,
    pg_temp.id('req_dan'))));
select pg_temp.check('B12 Un análisis consolidado se guarda como global (sin vendedor)',
  pg_temp.v('e') = '1'
  and (select scope = 'global' and seller_id is null from public.ai_insights where request_id = pg_temp.id('req_dan')));
select pg_temp.sin_sesion();

-- Cuotas
update public.ai_settings set seller_chat_per_day = (
  select count(*) from public.ai_requests where user_id = pg_temp.id('even') and kind = 'chat'
     and (created_at at time zone 'America/Guayaquil')::date = (now() at time zone 'America/Guayaquil')::date) where id = 1;
select pg_temp.como_servidor();
select pg_temp.check('B13 Con la cuota diaria agotada se rechaza (AI001)',
  pg_temp.error_de(format($$select public.ai_begin_request(%L, 'chat', %L, null, null, 'openai', 'm')$$, pg_temp.id('even'), pg_temp.id('even'))) like 'AI001%');
select pg_temp.sin_sesion();
update public.ai_settings set seller_chat_per_day = 500, monthly_budget_usd = 0 where id = 1;
select pg_temp.como_servidor();
select pg_temp.check('B14 Con el tope mensual alcanzado se rechaza (AI003)',
  pg_temp.error_de(format($$select public.ai_begin_request(%L, 'chat', %L, null, null, 'openai', 'm')$$, pg_temp.id('even'), pg_temp.id('even'))) like 'AI003%');
select pg_temp.sin_sesion();
update public.ai_settings set monthly_budget_usd = 1000, enabled = false where id = 1;
select pg_temp.como_servidor();
select pg_temp.check('B15 Con ANNYS AI desactivado se rechaza (AI004)',
  pg_temp.error_de(format($$select public.ai_begin_request(%L, 'chat', %L, null, null, 'openai', 'm')$$, pg_temp.id('even'), pg_temp.id('even'))) like 'AI004%');
select pg_temp.sin_sesion();
update public.ai_settings set enabled = true where id = 1;

-- ---------------------------------------------------------------- C. Lo que ve y hace cada usuario
select pg_temp.como(pg_temp.id('any'));
select pg_temp.check('C01 Any ve su análisis y no el de Even ni el consolidado',
  exists (select 1 from public.ai_insights where id = pg_temp.id('ins_any'))
  and not exists (select 1 from public.ai_insights where id = pg_temp.id('ins_even'))
  and not exists (select 1 from public.ai_insights where request_id = pg_temp.id('req_dan')));
select pg_temp.check('C02 Any no puede reescribir el texto de su análisis',
  pg_temp.error_de(format($$update public.ai_insights set description = 'cambiado' where id = %L$$, pg_temp.id('ins_any'))) like '42501%');
select pg_temp.guardar('e', coalesce(pg_temp.error_de(format($$update public.ai_insights set is_read = true, is_dismissed = true where id = %L$$, pg_temp.id('ins_any'))), 'sin error'));
select pg_temp.check('C03 Any puede marcar como leído y descartar lo suyo',
  pg_temp.v('e') = 'sin error'
  and (select is_read and is_dismissed from public.ai_insights where id = pg_temp.id('ins_any')));
update public.ai_insights set is_dismissed = true where id = pg_temp.id('ins_even');
select pg_temp.check('C04 Any no puede insertar análisis falsos',
  pg_temp.error_de(format($$insert into public.ai_insights (seller_id, insight_type, title, description) values (%L, 'summary', 'Falso', 'x')$$,
    pg_temp.id('any'))) like '42501%');
select pg_temp.check('C05 Any ve solo sus consumos',
  (select bool_and(user_id = pg_temp.id('any')) from public.ai_requests));
select pg_temp.guardar('e', coalesce(pg_temp.error_de($$update public.ai_settings set seller_chat_per_day = 499 where id = 1$$), 'sin error'));
select pg_temp.check('C06 Any no puede cambiar los límites',
  pg_temp.v('e') = 'sin error'
  and (select seller_chat_per_day from public.ai_settings) = 500);
select pg_temp.check('C07 ai_usage_today de Any cuenta su análisis de hoy',
  (public.ai_usage_today() ->> 'analysis_used')::int >= 1 and (public.ai_usage_today() ->> 'analysis_limit')::int = 100);
select pg_temp.como(pg_temp.id('even'));
select pg_temp.check('C08 Any no pudo descartar el análisis de Even',
  (select not is_dismissed from public.ai_insights where id = pg_temp.id('ins_even')));
select pg_temp.como(pg_temp.id('daniel'));
select pg_temp.check('C09 Daniel ve los análisis de todos (Any, Even y consolidado)',
  (select count(*) from public.ai_insights where request_id in (pg_temp.id('req_any'), pg_temp.id('req_even'), pg_temp.id('req_dan'))) = 4);
select pg_temp.guardar('e', coalesce(pg_temp.error_de($$update public.ai_settings set seller_chat_per_day = 25 where id = 1$$), 'sin error'));
select pg_temp.check('C10 Daniel puede cambiar los límites',
  pg_temp.v('e') = 'sin error'
  and (select seller_chat_per_day from public.ai_settings) = 25);
select pg_temp.como(null);
select pg_temp.check('C11 El público no ve análisis ni consumos',
  pg_temp.error_de($$select 1 from public.ai_insights limit 1$$) like '42501%'
  and pg_temp.error_de($$select 1 from public.ai_requests limit 1$$) like '42501%');
select pg_temp.sin_sesion();

-- ---------------------------------------------------------------- D. Reglas de datos
select pg_temp.check('D01 Un análisis global no puede tener vendedor',
  pg_temp.error_de(format($$insert into public.ai_insights (seller_id, insight_type, title, description, scope) values (%L, 'summary', 'Malo', 'x', 'global')$$,
    pg_temp.id('any'))) like '23514%');
select pg_temp.check('D02 Estados y tipos de pedido fuera de la lista se rechazan',
  pg_temp.error_de(format($$insert into public.ai_requests (user_id, kind) values (%L, 'imagen')$$, pg_temp.id('any'))) like '23514%'
  and pg_temp.error_de(format($$insert into public.ai_requests (user_id, kind, status) values (%L, 'chat', 'rejected')$$, pg_temp.id('any'))) like '23514%');
select pg_temp.check('D03 Límites fuera de rango se rechazan',
  pg_temp.error_de($$update public.ai_settings set seller_chat_per_day = 100000 where id = 1$$) like '23514%');
select pg_temp.check('D04 Solo existe una fila de configuración',
  pg_temp.error_de($$insert into public.ai_settings (id) values (2)$$) like '23514%');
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
