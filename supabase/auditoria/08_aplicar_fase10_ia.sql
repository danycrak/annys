-- =============================================================================
-- ANNYS · Fase 10 · Paquete para el SQL Editor de Supabase
-- Aplica la migración 20261209090000_annys_ai_fase10.sql:
--   · configuración de ANNYS AI (límites diarios y tope mensual, editable por el admin),
--   · registro de consumo ai_requests (solo cifras de uso, nunca textos),
--   · trazabilidad en ai_insights (periodo, modelo, quién lo pidió, vencimiento),
--   · funciones de servidor para la Edge Function annys-ai (cerradas a la app).
-- No borra datos ni reconstruye tablas. No cambia los permisos actuales de ai_insights.
-- Se puede ejecutar más de una vez.
-- REQUISITO: 07_aplicar_fase9_reportes.sql ya aplicado.
-- Uso: copia TODO este archivo en el SQL Editor y pulsa Run.
-- Resultado esperado al final: 7 filas con ok = true.
-- Después ejecuta supabase/tests/06_pruebas_fase10.sql (no deja datos).
-- =============================================================================
do $$
begin
  if to_regprocedure('public.report_summary(date, date, uuid)') is null then
    raise exception 'Falta la Fase 9: ejecuta primero 07_aplicar_fase9_reportes.sql';
  end if;
end $$;

begin;
-- =============================================================================
-- ANNYS · Fase 10: ANNYS AI (análisis con IA sobre cifras calculadas en SQL)
-- Migración 20261209090000. No borra datos ni reconstruye tablas; no debilita políticas.
-- Ver DIAGNOSTICO_FASE_10.md y DOCUMENTACION_SEGURIDAD_IA.md
-- REQUISITO: Fase 9 aplicada (report_summary, report_products, ...).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- P10-A. Configuración de ANNYS AI (una sola fila). La lee cualquier usuario activo;
-- solo el administrador la cambia. Los límites se pueden ajustar sin desplegar código.
-- -----------------------------------------------------------------------------
create table if not exists public.ai_settings (
  id smallint primary key default 1,
  enabled boolean not null default true,
  monthly_budget_usd numeric(10,2) not null default 10,
  seller_analysis_per_day integer not null default 5,
  seller_chat_per_day integer not null default 30,
  admin_analysis_per_day integer not null default 10,
  admin_chat_per_day integer not null default 60,
  updated_at timestamptz not null default now(),
  constraint ai_settings_single_row check (id = 1),
  constraint ai_settings_budget_check check (monthly_budget_usd >= 0 and monthly_budget_usd <= 1000),
  constraint ai_settings_limits_check check (
    seller_analysis_per_day between 0 and 100 and seller_chat_per_day between 0 and 500
    and admin_analysis_per_day between 0 and 100 and admin_chat_per_day between 0 and 500)
);
insert into public.ai_settings (id) values (1) on conflict (id) do nothing;

alter table public.ai_settings enable row level security;
drop policy if exists ai_settings_read on public.ai_settings;
create policy ai_settings_read on public.ai_settings for select to authenticated
  using ((select public.is_active_user()));
drop policy if exists ai_settings_admin_update on public.ai_settings;
create policy ai_settings_admin_update on public.ai_settings for update to authenticated
  using ((select public.is_admin()) and (select public.is_active_user()))
  with check ((select public.is_admin()) and (select public.is_active_user()));
revoke all on public.ai_settings from anon, authenticated;
grant select on public.ai_settings to authenticated;
grant update (enabled, monthly_budget_usd, seller_analysis_per_day, seller_chat_per_day,
              admin_analysis_per_day, admin_chat_per_day) on public.ai_settings to authenticated;
grant all on public.ai_settings to service_role;

-- -----------------------------------------------------------------------------
-- P10-B. Registro de consumo. Guarda SOLO cifras de uso, nunca el texto de las
-- preguntas ni de las respuestas. Nadie escribe desde el navegador.
-- -----------------------------------------------------------------------------
create table if not exists public.ai_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete restrict,
  seller_scope uuid references public.profiles(id) on delete restrict,
  kind text not null,
  status text not null default 'pending',
  provider text,
  model text,
  period_from date,
  period_to date,
  input_tokens integer not null default 0,
  cached_tokens integer not null default 0,
  output_tokens integer not null default 0,
  estimated_cost_usd numeric(12,6) not null default 0,
  error_code text,
  created_at timestamptz not null default now(),
  finished_at timestamptz,
  constraint ai_requests_kind_check check (kind in ('analysis', 'chat')),
  constraint ai_requests_status_check check (status in ('pending', 'ok', 'error')),
  constraint ai_requests_tokens_check check (input_tokens >= 0 and cached_tokens >= 0 and output_tokens >= 0
                                             and estimated_cost_usd >= 0),
  constraint ai_requests_error_len check (error_code is null or char_length(error_code) <= 120),
  constraint ai_requests_text_len check (char_length(coalesce(provider, '')) <= 40 and char_length(coalesce(model, '')) <= 80),
  constraint ai_requests_period_check check (period_from is null or period_to is null or period_from <= period_to)
);
create index if not exists ai_requests_user_created_idx on public.ai_requests (user_id, created_at desc);
create index if not exists ai_requests_created_idx on public.ai_requests (created_at);

alter table public.ai_requests enable row level security;
drop policy if exists ai_requests_owner_read on public.ai_requests;
create policy ai_requests_owner_read on public.ai_requests for select to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));
drop policy if exists ai_requests_require_active_user on public.ai_requests;
create policy ai_requests_require_active_user on public.ai_requests as restrictive for all to authenticated
  using ((select public.is_active_user())) with check ((select public.is_active_user()));
revoke all on public.ai_requests from anon, authenticated;
grant select on public.ai_requests to authenticated;
grant all on public.ai_requests to service_role;

-- -----------------------------------------------------------------------------
-- P10-C. ai_insights: trazabilidad (modelo, periodo, quién lo pidió) y límites.
-- Columnas nuevas opcionales; CHECK NOT VALID (no revisa filas antiguas).
-- Permisos de usuario SIN CAMBIOS: SELECT y UPDATE solo de is_read / is_dismissed.
-- -----------------------------------------------------------------------------
alter table public.ai_insights add column if not exists scope text;
alter table public.ai_insights add column if not exists period_from date;
alter table public.ai_insights add column if not exists period_to date;
alter table public.ai_insights add column if not exists provider text;
alter table public.ai_insights add column if not exists model text;
alter table public.ai_insights add column if not exists prompt_version text;
alter table public.ai_insights add column if not exists request_id uuid references public.ai_requests(id) on delete restrict;
alter table public.ai_insights add column if not exists requested_by uuid references public.profiles(id) on delete restrict;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'ai_insights_type_check') then
    alter table public.ai_insights add constraint ai_insights_type_check check (insight_type in
      ('summary', 'recommendation', 'featured_product', 'inventory_alert', 'profitability', 'expense')) not valid;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'ai_insights_text_check') then
    alter table public.ai_insights add constraint ai_insights_text_check check (
      char_length(btrim(title)) between 3 and 180 and char_length(description) between 1 and 4000) not valid;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'ai_insights_scope_check') then
    alter table public.ai_insights add constraint ai_insights_scope_check check (
      scope is null or (scope = 'global' and seller_id is null) or (scope = 'seller' and seller_id is not null)) not valid;
  end if;
end $$;
create index if not exists ai_insights_request_idx on public.ai_insights (request_id);
grant all on public.ai_insights to service_role;

-- -----------------------------------------------------------------------------
-- P10-D. Funciones de servidor. Solo las puede ejecutar la Edge Function con la
-- clave secreta (rol service_role). Revocadas a anon y authenticated.
-- -----------------------------------------------------------------------------

-- Reserva un uso: valida usuario, alcance, cuota diaria, pedido en curso y tope mensual.
-- Códigos: 42501 permiso, AI001 cuota diaria, AI002 pedido en curso, AI003 tope mensual, AI004 IA desactivada.
create or replace function public.ai_begin_request(p_user_id uuid, p_kind text, p_seller_scope uuid,
                                                   p_period_from date, p_period_to date,
                                                   p_provider text, p_model text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_profile public.profiles%rowtype;
  v_cfg public.ai_settings%rowtype;
  v_is_admin boolean;
  v_today date := (now() at time zone 'America/Guayaquil')::date;
  v_month_start timestamptz := (date_trunc('month', now() at time zone 'America/Guayaquil')) at time zone 'America/Guayaquil';
  v_used integer;
  v_limit integer;
  v_spent numeric;
  v_id uuid;
begin
  if p_kind not in ('analysis', 'chat') then
    raise exception 'Tipo de pedido no válido' using errcode = '22023';
  end if;
  select * into v_profile from public.profiles where id = p_user_id;
  if not found or not v_profile.active then
    raise exception 'Usuario inactivo o inexistente' using errcode = '42501';
  end if;
  v_is_admin := v_profile.role = 'admin';
  -- Defensa en profundidad: un vendedor solo puede analizar sus propios datos.
  if not v_is_admin and (p_seller_scope is null or p_seller_scope <> p_user_id) then
    raise exception 'No puedes analizar datos de otro vendedor' using errcode = '42501';
  end if;

  -- Un pedido a la vez por usuario (bloqueo hasta el final de la transacción).
  perform pg_advisory_xact_lock(hashtextextended('annys-ai:' || p_user_id::text, 0));

  select * into v_cfg from public.ai_settings where id = 1;
  if not found or not v_cfg.enabled then
    raise exception 'ANNYS AI está desactivado' using errcode = 'AI004';
  end if;

  if exists (select 1 from public.ai_requests where user_id = p_user_id and status = 'pending'
             and created_at > now() - interval '2 minutes') then
    raise exception 'Ya tienes un pedido en curso. Espera a que termine.' using errcode = 'AI002';
  end if;

  select count(*) into v_used from public.ai_requests
   where user_id = p_user_id and kind = p_kind
     and (created_at at time zone 'America/Guayaquil')::date = v_today;
  v_limit := case
    when p_kind = 'analysis' and v_is_admin then v_cfg.admin_analysis_per_day
    when p_kind = 'analysis' then v_cfg.seller_analysis_per_day
    when v_is_admin then v_cfg.admin_chat_per_day
    else v_cfg.seller_chat_per_day end;
  if v_used >= v_limit then
    raise exception 'Llegaste al límite diario (% de %). Vuelve mañana.', v_used, v_limit using errcode = 'AI001';
  end if;

  select coalesce(sum(estimated_cost_usd), 0) into v_spent from public.ai_requests where created_at >= v_month_start;
  if v_spent >= v_cfg.monthly_budget_usd then
    raise exception 'ANNYS AI alcanzó el tope de gasto de este mes' using errcode = 'AI003';
  end if;

  insert into public.ai_requests (user_id, seller_scope, kind, provider, model, period_from, period_to)
  values (p_user_id, p_seller_scope, p_kind, left(p_provider, 40), left(p_model, 80), p_period_from, p_period_to)
  returning id into v_id;
  return v_id;
end;
$$;

-- Cierra un pedido con su consumo. Solo pasa de pending a ok o error.
create or replace function public.ai_finish_request(p_request_id uuid, p_status text, p_input_tokens integer,
                                                    p_cached_tokens integer, p_output_tokens integer,
                                                    p_cost_usd numeric, p_error_code text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_status not in ('ok', 'error') then
    raise exception 'Estado no válido' using errcode = '22023';
  end if;
  update public.ai_requests
     set status = p_status,
         input_tokens = greatest(coalesce(p_input_tokens, 0), 0),
         cached_tokens = greatest(coalesce(p_cached_tokens, 0), 0),
         output_tokens = greatest(coalesce(p_output_tokens, 0), 0),
         estimated_cost_usd = greatest(coalesce(p_cost_usd, 0), 0),
         error_code = left(p_error_code, 120),
         finished_at = now()
   where id = p_request_id and status = 'pending';
  if not found then
    raise exception 'El pedido no existe o ya fue cerrado' using errcode = 'P0002';
  end if;
end;
$$;

-- Guarda los resultados de un análisis terminado. Valida tipos, prioridades y longitudes.
create or replace function public.ai_save_insights(p_request_id uuid, p_items jsonb, p_prompt_version text)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_req public.ai_requests%rowtype;
  v_item jsonb;
  v_count integer := 0;
begin
  select * into v_req from public.ai_requests where id = p_request_id for update;
  if not found or v_req.kind <> 'analysis' or v_req.status <> 'ok' then
    raise exception 'Solo se guardan resultados de un análisis terminado' using errcode = '22023';
  end if;
  if exists (select 1 from public.ai_insights where request_id = p_request_id) then
    raise exception 'Este análisis ya fue guardado' using errcode = '23505';
  end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 or jsonb_array_length(p_items) > 20 then
    raise exception 'Se esperan entre 1 y 20 resultados' using errcode = '22023';
  end if;
  for v_item in select * from jsonb_array_elements(p_items) loop
    insert into public.ai_insights (seller_id, insight_type, title, description, priority, data_reference,
                                    expires_at, scope, period_from, period_to, provider, model,
                                    prompt_version, request_id, requested_by)
    values (v_req.seller_scope, v_item->>'insight_type', btrim(v_item->>'title'), v_item->>'description',
            coalesce(v_item->>'priority', 'normal'), coalesce(v_item->'data_reference', '{}'::jsonb),
            now() + interval '90 days',
            case when v_req.seller_scope is null then 'global' else 'seller' end,
            v_req.period_from, v_req.period_to, v_req.provider, v_req.model,
            left(p_prompt_version, 40), v_req.id, v_req.user_id);
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

-- Uso de hoy del usuario que consulta (para la pantalla). Respeta RLS.
create or replace function public.ai_usage_today()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  with cfg as (select * from public.ai_settings where id = 1),
       me as (select public.is_admin() as admin),
       used as (
         select count(*) filter (where kind = 'analysis') as analysis,
                count(*) filter (where kind = 'chat') as chat
           from public.ai_requests
          where user_id = (select auth.uid())
            and (created_at at time zone 'America/Guayaquil')::date = (now() at time zone 'America/Guayaquil')::date)
  select jsonb_build_object(
    'enabled', coalesce((select enabled from cfg), false),
    'analysis_used', (select analysis from used),
    'analysis_limit', (select case when me.admin then cfg.admin_analysis_per_day else cfg.seller_analysis_per_day end from cfg, me),
    'chat_used', (select chat from used),
    'chat_limit', (select case when me.admin then cfg.admin_chat_per_day else cfg.seller_chat_per_day end from cfg, me));
$$;

revoke all on function public.ai_begin_request(uuid, text, uuid, date, date, text, text) from public, anon, authenticated;
revoke all on function public.ai_finish_request(uuid, text, integer, integer, integer, numeric, text) from public, anon, authenticated;
revoke all on function public.ai_save_insights(uuid, jsonb, text) from public, anon, authenticated;
revoke all on function public.ai_usage_today() from public, anon;
grant execute on function public.ai_begin_request(uuid, text, uuid, date, date, text, text),
  public.ai_finish_request(uuid, text, integer, integer, integer, numeric, text),
  public.ai_save_insights(uuid, jsonb, text) to service_role;
grant execute on function public.ai_usage_today() to authenticated;
commit;

-- Avisa a la API (PostgREST) para que vea las tablas y funciones nuevas.
notify pgrst, 'reload schema';

-- Verificación (solo lectura)
select 'Configuración de ANNYS AI creada (1 fila, activada)' as comprobacion,
       (select count(*) = 1 and bool_and(enabled) from public.ai_settings) as ok
union all
select 'Registro de consumo con RLS y sin escritura desde la app',
       (select relrowsecurity from pg_class where oid = 'public.ai_requests'::regclass)
       and has_table_privilege('authenticated', 'public.ai_requests', 'select')
       and not has_table_privilege('authenticated', 'public.ai_requests', 'insert')
       and not has_table_privilege('authenticated', 'public.ai_requests', 'update')
union all
select 'ai_insights: la app sigue sin poder insertar ni reescribir textos',
       not has_table_privilege('authenticated', 'public.ai_insights', 'insert')
       and not has_column_privilege('authenticated', 'public.ai_insights', 'description', 'update')
       and has_column_privilege('authenticated', 'public.ai_insights', 'is_dismissed', 'update')
union all
select 'ai_insights: columnas de trazabilidad',
       (select count(*) from information_schema.columns where table_schema = 'public' and table_name = 'ai_insights'
          and column_name in ('scope', 'period_from', 'period_to', 'provider', 'model', 'prompt_version', 'request_id', 'requested_by')) = 8
union all
select 'Funciones de servidor cerradas a la app',
       not has_function_privilege('authenticated', 'public.ai_begin_request(uuid, text, uuid, date, date, text, text)', 'execute')
       and not has_function_privilege('anon', 'public.ai_begin_request(uuid, text, uuid, date, date, text, text)', 'execute')
       and not has_function_privilege('authenticated', 'public.ai_save_insights(uuid, jsonb, text)', 'execute')
union all
select 'Funciones de servidor disponibles para la Edge Function',
       has_function_privilege('service_role', 'public.ai_begin_request(uuid, text, uuid, date, date, text, text)', 'execute')
       and has_function_privilege('service_role', 'public.ai_finish_request(uuid, text, integer, integer, integer, numeric, text)', 'execute')
       and has_function_privilege('service_role', 'public.ai_save_insights(uuid, jsonb, text)', 'execute')
union all
select 'Uso diario visible para la app (ai_usage_today)',
       has_function_privilege('authenticated', 'public.ai_usage_today()', 'execute')
       and not has_function_privilege('anon', 'public.ai_usage_today()', 'execute');
