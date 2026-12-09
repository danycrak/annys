-- =============================================================================
-- ANNYS · Migración 01 · Tipos enumerados y funciones utilitarias
-- =============================================================================
-- Valores en inglés (estables para el código); la interfaz los traduce al español.

create type public.user_role as enum ('admin', 'seller');

create type public.movement_type as enum (
  'in',          -- Entrada (compra / reposición)
  'out',         -- Salida (merma, uso interno, regalo)
  'adjustment',  -- Ajuste (conteo físico)
  'sale',        -- Venta (lo genera create_sale)
  'return'       -- Devolución (lo genera refund_sale)
);

create type public.payment_status as enum (
  'pending',   -- Pendiente
  'partial',   -- Parcial
  'paid',      -- Pagado
  'refunded'   -- Devuelto
);

-- Zona horaria de negocio para agrupar ventas y gastos por mes.
create or replace function public.business_timezone()
returns text
language sql
immutable
set search_path = ''
as $$ select 'America/Guayaquil'::text $$;

-- Mantiene updated_at al día en cualquier tabla que lo tenga.
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- Convierte un texto en slug simple (minúsculas, sin tildes, guiones).
create or replace function public.slugify(p_text text)
returns text
language sql
immutable
set search_path = ''
as $$
  select trim(both '-' from regexp_replace(
    lower(translate(coalesce(p_text, ''),
      'ÁÉÍÓÚÜÑáéíóúüñ', 'AEIOUUNaeiouun')),
    '[^a-z0-9]+', '-', 'g'))
$$;
