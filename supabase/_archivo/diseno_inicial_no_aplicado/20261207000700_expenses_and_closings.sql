-- =============================================================================
-- ANNYS · Migración 07 · Gastos y cierres mensuales
-- =============================================================================

create table public.expenses (
  id            uuid primary key default gen_random_uuid(),
  seller_id     uuid not null references public.profiles (id) on delete restrict,
  description   text not null check (char_length(trim(description)) between 2 and 200),
  category      text not null default 'otros' check (char_length(category) between 2 and 60),
  amount        numeric(12, 2) not null check (amount > 0),
  expense_date  date not null default (now() at time zone 'America/Guayaquil')::date,
  notes         text check (notes is null or char_length(notes) <= 1000),
  created_by    uuid references public.profiles (id) on delete set null default auth.uid(),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

comment on table public.expenses is 'Gastos individuales de cada vendedor (envíos, empaques, publicidad, etc.).';
comment on column public.expenses.category is 'Texto libre sugerido: transporte, empaque, publicidad, servicios, comisiones, otros.';

create index expenses_seller_date_idx on public.expenses (seller_id, expense_date desc);

create trigger expenses_set_updated_at
  before update on public.expenses
  for each row execute function public.set_updated_at();

create table public.monthly_closings (
  id                uuid primary key default gen_random_uuid(),
  seller_id         uuid not null references public.profiles (id) on delete restrict,
  year              integer not null check (year between 2024 and 2100),
  month             integer not null check (month between 1 and 12),
  total_sales       numeric(14, 2) not null default 0,
  total_units_sold  integer not null default 0,
  total_cost        numeric(14, 2) not null default 0,
  gross_profit      numeric(14, 2) not null default 0,
  total_expenses    numeric(14, 2) not null default 0,
  net_profit        numeric(14, 2) not null default 0,
  pending_payments  numeric(14, 2) not null default 0,
  inventory_value   numeric(14, 2) not null default 0,
  closing_date      timestamptz not null default now(),
  closing_data      jsonb not null default '{}'::jsonb,
  closed_by         uuid references public.profiles (id) on delete set null default auth.uid(),
  created_at        timestamptz not null default now(),
  constraint monthly_closings_unique_period unique (seller_id, year, month)
);

comment on table public.monthly_closings is 'Fotografía histórica e inmutable de los resultados de un mes por vendedor. Se crea con close_month.';

-- ¿El mes de esta fecha ya está cerrado para este vendedor?
create or replace function public.is_period_closed(p_seller_id uuid, p_date date)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.monthly_closings
    where seller_id = p_seller_id
      and year = extract(year from p_date)::int
      and month = extract(month from p_date)::int
  );
$$;

create or replace function public.expenses_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op in ('INSERT', 'UPDATE') then
    if tg_op = 'INSERT' and auth.uid() is not null and not public.is_admin() then
      new.seller_id := auth.uid();
    end if;
    if tg_op = 'UPDATE' and new.seller_id is distinct from old.seller_id then
      raise exception 'No se puede cambiar el vendedor de un gasto' using errcode = '42501';
    end if;
    if public.is_period_closed(new.seller_id, new.expense_date) then
      raise exception 'El mes % ya está cerrado', to_char(new.expense_date, 'MM/YYYY');
    end if;
  end if;
  if tg_op in ('UPDATE', 'DELETE') and public.is_period_closed(old.seller_id, old.expense_date) then
    raise exception 'El mes % ya está cerrado', to_char(old.expense_date, 'MM/YYYY');
  end if;
  return coalesce(new, old);
end;
$$;

create trigger expenses_guard
  before insert or update or delete on public.expenses
  for each row execute function public.expenses_guard();
