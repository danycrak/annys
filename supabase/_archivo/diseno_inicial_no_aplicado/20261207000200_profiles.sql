-- =============================================================================
-- ANNYS · Migración 02 · Perfiles de usuario y funciones de rol
-- =============================================================================

create table public.profiles (
  id               uuid primary key references auth.users (id) on delete restrict,
  full_name        text not null default '' check (char_length(full_name) <= 120),
  email            text not null,
  phone            text check (phone is null or phone ~ '^\+?[0-9 ()-]{7,20}$'),
  whatsapp_number  text check (whatsapp_number is null or whatsapp_number ~ '^[0-9]{8,15}$'),
  role             public.user_role not null default 'seller',
  active           boolean not null default false,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);

comment on table public.profiles is 'Perfil de cada usuario de Supabase Auth (vendedores y administrador).';
comment on column public.profiles.whatsapp_number is 'Solo dígitos, formato internacional sin "+", ej. 593991234567.';
comment on column public.profiles.active is 'Los usuarios nuevos nacen inactivos; el administrador los activa.';

create unique index profiles_email_key on public.profiles (lower(email));
create index profiles_role_active_idx on public.profiles (role, active);

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- -----------------------------------------------------------------------------
-- Funciones de rol. SECURITY DEFINER para poder leer profiles sin recursión de RLS.
-- -----------------------------------------------------------------------------
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin' and active
  );
$$;

-- Usuario autenticado con perfil activo (admin o vendedor).
create or replace function public.is_active_user()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and active
  );
$$;

-- -----------------------------------------------------------------------------
-- Alta automática de perfil cuando se crea un usuario en Supabase Auth.
-- Siempre nace como 'seller' e inactivo: nunca se toma el rol de los metadatos.
-- -----------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, email, full_name)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data ->> 'full_name', '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Usuarios que ya existían antes de esta migración.
insert into public.profiles (id, email)
select u.id, coalesce(u.email, '')
from auth.users u
on conflict (id) do nothing;

-- -----------------------------------------------------------------------------
-- Protección contra escalada de privilegios.
-- Un usuario que no es admin no puede cambiar role, active, email ni id,
-- aunque manipule la petición desde el navegador.
-- -----------------------------------------------------------------------------
create or replace function public.protect_profile_fields()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- auth.uid() nulo = operación de servidor (SQL Editor, service_role, migraciones).
  if auth.uid() is not null and not public.is_admin() then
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
     and not exists (
       select 1 from public.profiles
       where role = 'admin' and active and id <> old.id
     ) then
    raise exception 'Debe existir al menos un administrador activo';
  end if;

  return new;
end;
$$;

create trigger profiles_protect_fields
  before update on public.profiles
  for each row execute function public.protect_profile_fields();
