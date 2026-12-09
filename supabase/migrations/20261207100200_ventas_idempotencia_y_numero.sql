-- =============================================================================
-- ANNYS · Corrección P04 · Número de venta e idempotencia
-- Añade 2 columnas a sales (tabla vacía en la auditoría). No renombra nada.
-- =============================================================================

create sequence if not exists public.sales_number_seq;

alter table public.sales
  add column if not exists sale_number text
    default ('V-' || lpad(nextval('public.sales_number_seq')::text, 6, '0')),
  add column if not exists client_request_id uuid;

comment on column public.sales.sale_number is 'Número legible de la venta (V-000001).';
comment on column public.sales.client_request_id is 'UUID que genera la app por cada venta; evita duplicados si se reintenta.';

create unique index if not exists sales_sale_number_key on public.sales (sale_number);
create unique index if not exists sales_seller_request_key
  on public.sales (seller_id, client_request_id) where client_request_id is not null;

-- Monto pagado nunca mayor que el total.
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'sales_amount_paid_le_total'
                   and conrelid = 'public.sales'::regclass) then
    alter table public.sales add constraint sales_amount_paid_le_total check (amount_paid <= total);
  end if;
end;
$$;

-- La secuencia solo la usa create_sale() (que corre con permisos del propietario).
revoke all on sequence public.sales_number_seq from public, anon, authenticated;
