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
