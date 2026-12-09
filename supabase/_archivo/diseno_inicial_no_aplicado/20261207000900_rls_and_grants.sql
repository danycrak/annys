-- =============================================================================
-- ANNYS · Migración 09 · Row Level Security y privilegios
-- =============================================================================
-- Principio: nadie tiene acceso salvo lo que se concede aquí de forma explícita.
--   · anon           → visitante sin sesión (catálogo público).
--   · authenticated  → vendedores y administrador con sesión.
-- RLS decide QUÉ FILAS ve cada uno; los GRANT deciden QUÉ OPERACIONES y columnas.
-- Se usa (select auth.uid()) para que Postgres lo evalúe una sola vez por consulta.

-- 1) Activar RLS en todas las tablas -----------------------------------------
alter table public.profiles            enable row level security;
alter table public.categories          enable row level security;
alter table public.products            enable row level security;
alter table public.product_images      enable row level security;
alter table public.inventory_movements enable row level security;
alter table public.sales               enable row level security;
alter table public.sale_items          enable row level security;
alter table public.expenses            enable row level security;
alter table public.monthly_closings    enable row level security;
alter table public.ai_insights         enable row level security;
alter table public.audit_logs          enable row level security;

-- 2) Quitar los permisos amplios que Supabase concede por defecto ------------
revoke all on all tables    in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;
revoke execute on all functions in schema public from public, anon, authenticated;

-- 3) Conceder solo lo necesario -----------------------------------------------
grant select on public.categories to anon, authenticated;
grant insert, update, delete on public.categories to authenticated;

grant select on public.profiles to authenticated;
grant update (full_name, phone, whatsapp_number, role, active) on public.profiles to authenticated;

grant select, insert, delete on public.products to authenticated;
grant update (category_id, name, description, cost_price, sale_price, minimum_stock, active, featured)
  on public.products to authenticated;

grant select, insert, update, delete on public.product_images to authenticated;
grant select on public.inventory_movements to authenticated;

grant select on public.sales to authenticated;
grant update (customer_name, customer_phone, payment_method, notes, amount_paid)
  on public.sales to authenticated;
grant select on public.sale_items to authenticated;

grant select, insert, update, delete on public.expenses to authenticated;
grant select on public.monthly_closings to authenticated;
grant select on public.ai_insights to authenticated;
grant select on public.audit_logs to authenticated;

-- Funciones que usan las políticas (se evalúan con el rol del usuario).
grant execute on function public.is_admin() to anon, authenticated;
grant execute on function public.is_active_user() to anon, authenticated;
grant execute on function public.slugify(text) to anon, authenticated;
grant execute on function public.business_timezone() to anon, authenticated;

-- 4) Políticas ----------------------------------------------------------------

-- profiles: cada uno ve y edita su perfil; el admin ve y edita todos.
-- (Los campos role/active/email los protege el trigger profiles_protect_fields.)
create policy profiles_select on public.profiles
  for select to authenticated
  using (id = (select auth.uid()) or (select public.is_admin()));

create policy profiles_update on public.profiles
  for update to authenticated
  using ((id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()))
  with check ((id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()));

-- categories: el público ve las activas; solo el admin crea, edita o elimina.
create policy categories_select_public on public.categories
  for select to anon
  using (active);

create policy categories_select_auth on public.categories
  for select to authenticated
  using (active or (select public.is_admin()));

create policy categories_insert_admin on public.categories
  for insert to authenticated
  with check ((select public.is_admin()));

create policy categories_update_admin on public.categories
  for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

create policy categories_delete_admin on public.categories
  for delete to authenticated
  using ((select public.is_admin()));

-- products: el vendedor solo sus productos; el admin todos.
-- El público NO lee esta tabla (no tiene GRANT): usa la vista catalog_products.
create policy products_select on public.products
  for select to authenticated
  using ((seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()));

create policy products_insert on public.products
  for insert to authenticated
  with check ((seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()));

create policy products_update on public.products
  for update to authenticated
  using ((seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()))
  with check ((seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()));

create policy products_delete on public.products
  for delete to authenticated
  using ((seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()));

-- product_images: según el dueño del producto.
create policy product_images_all on public.product_images
  for all to authenticated
  using (exists (
    select 1 from public.products p
    where p.id = product_id
      and ((p.seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()))
  ))
  with check (exists (
    select 1 from public.products p
    where p.id = product_id
      and ((p.seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()))
  ));

-- inventory_movements: solo lectura (se escriben con funciones).
create policy inventory_movements_select on public.inventory_movements
  for select to authenticated
  using ((seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()));

-- sales: el vendedor ve y edita (campos permitidos) sus ventas; el admin todas.
create policy sales_select on public.sales
  for select to authenticated
  using ((seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()));

create policy sales_update on public.sales
  for update to authenticated
  using ((seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()))
  with check ((seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()));

create policy sale_items_select on public.sale_items
  for select to authenticated
  using (exists (
    select 1 from public.sales s
    where s.id = sale_id
      and ((s.seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()))
  ));

-- expenses: cada vendedor administra sus gastos; el admin todos.
create policy expenses_all on public.expenses
  for all to authenticated
  using ((seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()))
  with check ((seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()));

-- monthly_closings: solo lectura (se crean con close_month).
create policy monthly_closings_select on public.monthly_closings
  for select to authenticated
  using ((seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()));

-- ai_insights: el vendedor ve las suyas; el admin todas (incluidas las globales).
create policy ai_insights_select on public.ai_insights
  for select to authenticated
  using ((seller_id = (select auth.uid()) and (select public.is_active_user())) or (select public.is_admin()));

-- audit_logs: solo el administrador.
create policy audit_logs_select_admin on public.audit_logs
  for select to authenticated
  using ((select public.is_admin()));
