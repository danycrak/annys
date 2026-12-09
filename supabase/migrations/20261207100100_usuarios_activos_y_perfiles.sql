-- =============================================================================
-- ANNYS · Correcciones P07 y P11 · Usuarios activos y perfiles automáticos
-- Incremental e idempotente. No cambia roles ni datos de Daniel, Any y Even.
-- =============================================================================

-- P07 · current_user_role(): misma firma y permisos; solo añade "perfil activo".
-- Así un admin desactivado deja de ser admin (is_admin() usa esta función).
create or replace function public.current_user_role()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select p.role
  from public.profiles as p
  where p.id = (select auth.uid())
    and p.active
  limit 1;
$$;

-- Usuario autenticado con perfil activo (admin o seller).
create or replace function public.is_active_user()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.current_user_role() is not null;
$$;

revoke execute on function public.is_active_user() from public;
grant execute on function public.is_active_user() to anon, authenticated;

-- P07 · Política RESTRICTIVA: se SUMA a las existentes (no las reemplaza).
-- Para cualquier operación de un usuario autenticado exige perfil activo.
-- No se aplica a profiles (para que la app pueda mostrar "cuenta inactiva") ni a categories.
do $$
declare
  t text;
begin
  foreach t in array array['products', 'product_images', 'inventory_movements', 'sales', 'sale_items',
                           'expenses', 'monthly_closings', 'ai_insights'] loop
    execute format('drop policy if exists %I on public.%I', t || '_require_active_user', t);
    execute format(
      'create policy %I on public.%I as restrictive for all to authenticated
         using ((select public.is_active_user())) with check ((select public.is_active_user()))',
      t || '_require_active_user', t);
  end loop;
end;
$$;

-- P11 · Usuarios nuevos: nacen inactivos (los tres perfiles actuales no cambian).
alter table public.profiles alter column active set default false;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, email, full_name, role, active)
  values (
    new.id,
    coalesce(new.email, new.id::text || '@sin-correo.local'),
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''), split_part(coalesce(new.email, 'usuario'), '@', 1)),
    'seller',   -- nunca se toma el rol de los metadatos
    false       -- el administrador lo activa
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

revoke execute on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- El admin podrá activar vendedores y cambiar roles desde la app (fase 3).
-- Un trigger impide que alguien que no es admin cambie role, active o email.
grant update (role, active) on public.profiles to authenticated;

create or replace function public.protect_profile_fields()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- auth.uid() nulo = SQL Editor o backend con service_role.
  if (select auth.uid()) is not null and not public.is_admin() then
    if new.role is distinct from old.role
       or new.active is distinct from old.active
       or new.email is distinct from old.email
       or new.id is distinct from old.id then
      raise exception 'No tienes permiso para cambiar el rol, el estado o el correo del perfil'
        using errcode = '42501';
    end if;
  end if;

  -- Siempre debe quedar al menos un administrador activo.
  if old.role = 'admin' and old.active
     and (new.role <> 'admin' or not new.active)
     and not exists (select 1 from public.profiles
                     where role = 'admin' and active and id <> old.id) then
    raise exception 'Debe existir al menos un administrador activo';
  end if;

  return new;
end;
$$;

revoke execute on function public.protect_profile_fields() from public, anon, authenticated;

drop trigger if exists profiles_protect_fields on public.profiles;
create trigger profiles_protect_fields
  before update on public.profiles
  for each row execute function public.protect_profile_fields();
