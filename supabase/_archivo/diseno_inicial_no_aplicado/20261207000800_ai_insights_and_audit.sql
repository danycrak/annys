-- =============================================================================
-- ANNYS · Migración 08 · Recomendaciones de IA y auditoría
-- =============================================================================

create table public.ai_insights (
  id              uuid primary key default gen_random_uuid(),
  seller_id       uuid references public.profiles (id) on delete restrict,
  insight_type    text not null check (insight_type in
                    ('sales', 'profitability', 'inventory', 'slow_moving', 'pricing', 'general')),
  title           text not null check (char_length(title) between 3 and 200),
  description     text not null,
  data_reference  jsonb not null default '{}'::jsonb,
  created_at      timestamptz not null default now()
);

comment on table public.ai_insights is 'Recomendaciones de la futura IA comercial. seller_id nulo = recomendación global (solo admin). Las escribe el backend (Edge Function con service_role).';

create index ai_insights_seller_idx on public.ai_insights (seller_id, created_at desc);

create table public.audit_logs (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid references public.profiles (id) on delete set null,
  action      text not null,
  entity      text not null,
  entity_id   uuid,
  details     jsonb not null default '{}'::jsonb,
  created_at  timestamptz not null default now()
);

comment on table public.audit_logs is 'Bitácora de operaciones importantes. La escriben triggers y funciones; solo la lee el administrador.';

create index audit_logs_entity_idx on public.audit_logs (entity, entity_id);
create index audit_logs_user_idx on public.audit_logs (user_id, created_at desc);
create index audit_logs_created_idx on public.audit_logs (created_at desc);

-- Registra INSERT / UPDATE / DELETE. En UPDATE guarda solo los campos que cambiaron.
create or replace function public.audit_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old jsonb := case when tg_op <> 'INSERT' then to_jsonb(old) end;
  v_new jsonb := case when tg_op <> 'DELETE' then to_jsonb(new) end;
  v_details jsonb;
  v_user uuid := auth.uid();
begin
  if tg_op = 'UPDATE' then
    select coalesce(jsonb_object_agg(n.key, jsonb_build_object('antes', v_old -> n.key, 'despues', n.value)), '{}'::jsonb)
      into v_details
    from jsonb_each(v_new) n
    where n.key not in ('updated_at')
      and (v_old -> n.key) is distinct from n.value;
    if v_details = '{}'::jsonb then
      return new;
    end if;
  elsif tg_op = 'INSERT' then
    v_details := v_new - 'updated_at';
  else
    v_details := v_old;
  end if;

  insert into public.audit_logs (user_id, action, entity, entity_id, details)
  values (
    case when exists (select 1 from public.profiles where id = v_user) then v_user end,
    lower(tg_op),
    tg_table_name,
    coalesce((v_new ->> 'id'), (v_old ->> 'id'))::uuid,
    v_details
  );
  return coalesce(new, old);
end;
$$;

create trigger audit_profiles after insert or update or delete on public.profiles
  for each row execute function public.audit_trigger();
create trigger audit_categories after insert or update or delete on public.categories
  for each row execute function public.audit_trigger();
create trigger audit_products after insert or update or delete on public.products
  for each row execute function public.audit_trigger();
create trigger audit_product_images after insert or delete on public.product_images
  for each row execute function public.audit_trigger();
create trigger audit_sales after insert or update on public.sales
  for each row execute function public.audit_trigger();
create trigger audit_expenses after insert or update or delete on public.expenses
  for each row execute function public.audit_trigger();
create trigger audit_monthly_closings after insert on public.monthly_closings
  for each row execute function public.audit_trigger();
