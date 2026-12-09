-- =============================================================================
-- ANNYS · Migración 03 · Categorías dinámicas
-- =============================================================================

create table public.categories (
  id           uuid primary key default gen_random_uuid(),
  name         text not null check (char_length(trim(name)) between 2 and 60),
  slug         text not null,
  description  text check (description is null or char_length(description) <= 500),
  icon         text check (icon is null or icon ~ '^[A-Za-z0-9-]{1,40}$'),
  sort_order   integer not null default 0,
  active       boolean not null default true,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

comment on table public.categories is 'Categorías de producto. Se desactivan, no se eliminan, si tienen productos.';
comment on column public.categories.icon is 'Nombre de ícono de Lucide React, ej. "cpu", "shopping-bag", "gem".';

create unique index categories_name_key on public.categories (lower(name));
create unique index categories_slug_key on public.categories (slug);

create or replace function public.categories_set_slug()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.slug is null or new.slug = '' or (tg_op = 'UPDATE' and new.name is distinct from old.name and new.slug = old.slug) then
    new.slug := public.slugify(new.name);
  end if;
  return new;
end;
$$;

create trigger categories_slug
  before insert or update on public.categories
  for each row execute function public.categories_set_slug();

create trigger categories_set_updated_at
  before update on public.categories
  for each row execute function public.set_updated_at();
