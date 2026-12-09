-- =============================================================================
-- ANNYS · LÍNEA BASE · Estructura existente en producción (creada desde el SQL Editor)
-- =============================================================================
-- ⚠️ ESTA MIGRACIÓN YA ESTÁ APLICADA EN PRODUCCIÓN. NO LA EJECUTES ALLÍ.
-- Se reconstruyó a partir de la inspección del 7-dic-2026
-- (supabase/auditoria/resultado_inspeccion.json) para:
--   · documentar en el repositorio la estructura real,
--   · recrear la base en local o en un proyecto de pruebas,
--   · que la CLI de Supabase la registre como aplicada:
--       npx supabase migration repair --status applied 20261207090000
-- No incluye datos (perfiles, usuarios).
-- =============================================================================

create table if not exists public.profiles (
  id uuid not null,
  full_name character varying(120) not null,
  email character varying(255) not null,
  phone character varying(30),
  whatsapp_number character varying(30),
  role character varying(20) default 'seller'::character varying not null,
  active boolean default true not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  constraint profiles_pkey PRIMARY KEY (id),
  constraint profiles_email_key UNIQUE (email),
  constraint profiles_role_check CHECK (((role)::text = ANY ((ARRAY['admin'::character varying, 'seller'::character varying])::text[]))),
  constraint profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE RESTRICT
);

create table if not exists public.categories (
  id uuid default gen_random_uuid() not null,
  name character varying(100) not null,
  description text,
  icon character varying(60),
  active boolean default true not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  constraint categories_pkey PRIMARY KEY (id)
);

create table if not exists public.products (
  id uuid default gen_random_uuid() not null,
  seller_id uuid not null,
  category_id uuid,
  name character varying(180) not null,
  description text,
  cost_price numeric(12,2) default 0 not null,
  sale_price numeric(12,2) not null,
  stock integer default 0 not null,
  minimum_stock integer default 1 not null,
  active boolean default true not null,
  featured boolean default false not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  constraint products_pkey PRIMARY KEY (id),
  constraint products_cost_price_check CHECK ((cost_price >= (0)::numeric)),
  constraint products_minimum_stock_check CHECK ((minimum_stock >= 0)),
  constraint products_sale_price_check CHECK ((sale_price >= (0)::numeric)),
  constraint products_stock_check CHECK ((stock >= 0)),
  constraint products_category_id_fkey FOREIGN KEY (category_id) REFERENCES public.categories(id) ON DELETE RESTRICT,
  constraint products_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES public.profiles(id) ON DELETE RESTRICT
);

create table if not exists public.product_images (
  id uuid default gen_random_uuid() not null,
  product_id uuid not null,
  storage_path text not null,
  is_primary boolean default false not null,
  sort_order integer default 0 not null,
  created_at timestamp with time zone default now() not null,
  constraint product_images_pkey PRIMARY KEY (id),
  constraint product_images_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE RESTRICT
);

create table if not exists public.inventory_movements (
  id uuid default gen_random_uuid() not null,
  product_id uuid not null,
  seller_id uuid not null,
  movement_type character varying(20) not null,
  quantity integer not null,
  previous_stock integer not null,
  new_stock integer not null,
  description text,
  reference_id uuid,
  created_at timestamp with time zone default now() not null,
  constraint inventory_movements_pkey PRIMARY KEY (id),
  constraint inventory_movements_movement_type_check CHECK (((movement_type)::text = ANY ((ARRAY['entry'::character varying, 'exit'::character varying, 'adjustment'::character varying, 'sale'::character varying, 'return'::character varying])::text[]))),
  constraint inventory_movements_new_stock_check CHECK ((new_stock >= 0)),
  constraint inventory_movements_previous_stock_check CHECK ((previous_stock >= 0)),
  constraint inventory_movements_quantity_check CHECK ((quantity > 0)),
  constraint inventory_movements_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE RESTRICT,
  constraint inventory_movements_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES public.profiles(id) ON DELETE RESTRICT
);

create table if not exists public.sales (
  id uuid default gen_random_uuid() not null,
  seller_id uuid not null,
  sale_date timestamp with time zone default now() not null,
  customer_name character varying(150),
  customer_phone character varying(30),
  subtotal numeric(12,2) default 0 not null,
  discount numeric(12,2) default 0 not null,
  total numeric(12,2) default 0 not null,
  amount_paid numeric(12,2) default 0 not null,
  payment_status character varying(20) default 'pending'::character varying not null,
  payment_method character varying(30),
  sale_status character varying(20) default 'completed'::character varying not null,
  notes text,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  constraint sales_pkey PRIMARY KEY (id),
  constraint sales_amount_paid_check CHECK ((amount_paid >= (0)::numeric)),
  constraint sales_check CHECK ((discount <= subtotal)),
  constraint sales_check1 CHECK ((total = (subtotal - discount))),
  constraint sales_discount_check CHECK ((discount >= (0)::numeric)),
  constraint sales_payment_status_check CHECK (((payment_status)::text = ANY ((ARRAY['pending'::character varying, 'partial'::character varying, 'paid'::character varying])::text[]))),
  constraint sales_sale_status_check CHECK (((sale_status)::text = ANY ((ARRAY['completed'::character varying, 'cancelled'::character varying, 'returned'::character varying])::text[]))),
  constraint sales_subtotal_check CHECK ((subtotal >= (0)::numeric)),
  constraint sales_total_check CHECK ((total >= (0)::numeric)),
  constraint sales_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES public.profiles(id) ON DELETE RESTRICT
);

create table if not exists public.sale_items (
  id uuid default gen_random_uuid() not null,
  sale_id uuid not null,
  product_id uuid not null,
  product_name character varying(180) not null,
  quantity integer not null,
  unit_price numeric(12,2) not null,
  unit_cost numeric(12,2) not null,
  line_total numeric(12,2) not null,
  created_at timestamp with time zone default now() not null,
  constraint sale_items_pkey PRIMARY KEY (id),
  constraint sale_items_check CHECK ((line_total = ((quantity)::numeric * unit_price))),
  constraint sale_items_line_total_check CHECK ((line_total >= (0)::numeric)),
  constraint sale_items_quantity_check CHECK ((quantity > 0)),
  constraint sale_items_unit_cost_check CHECK ((unit_cost >= (0)::numeric)),
  constraint sale_items_unit_price_check CHECK ((unit_price >= (0)::numeric)),
  constraint sale_items_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id) ON DELETE RESTRICT,
  constraint sale_items_sale_id_fkey FOREIGN KEY (sale_id) REFERENCES public.sales(id) ON DELETE RESTRICT
);

create table if not exists public.expenses (
  id uuid default gen_random_uuid() not null,
  seller_id uuid not null,
  description character varying(200) not null,
  expense_category character varying(100),
  amount numeric(12,2) not null,
  expense_date date default CURRENT_DATE not null,
  payment_method character varying(30),
  receipt_path text,
  notes text,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  constraint expenses_pkey PRIMARY KEY (id),
  constraint expenses_amount_check CHECK ((amount > (0)::numeric)),
  constraint expenses_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES public.profiles(id) ON DELETE RESTRICT
);

create table if not exists public.monthly_closings (
  id uuid default gen_random_uuid() not null,
  seller_id uuid not null,
  period_start date not null,
  period_end date not null,
  total_sales numeric(12,2) default 0 not null,
  total_cost numeric(12,2) default 0 not null,
  gross_profit numeric(12,2) default 0 not null,
  total_expenses numeric(12,2) default 0 not null,
  net_profit numeric(12,2) default 0 not null,
  amount_collected numeric(12,2) default 0 not null,
  amount_pending numeric(12,2) default 0 not null,
  inventory_value numeric(12,2) default 0 not null,
  snapshot jsonb default '{}'::jsonb not null,
  closed_at timestamp with time zone default now() not null,
  closed_by uuid,
  constraint monthly_closings_pkey PRIMARY KEY (id),
  constraint monthly_closings_amount_collected_check CHECK ((amount_collected >= (0)::numeric)),
  constraint monthly_closings_amount_pending_check CHECK ((amount_pending >= (0)::numeric)),
  constraint monthly_closings_check CHECK ((period_end >= period_start)),
  constraint monthly_closings_total_cost_check CHECK ((total_cost >= (0)::numeric)),
  constraint monthly_closings_total_expenses_check CHECK ((total_expenses >= (0)::numeric)),
  constraint monthly_closings_total_sales_check CHECK ((total_sales >= (0)::numeric)),
  constraint monthly_closings_closed_by_fkey FOREIGN KEY (closed_by) REFERENCES public.profiles(id) ON DELETE RESTRICT,
  constraint monthly_closings_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES public.profiles(id) ON DELETE RESTRICT
);

create table if not exists public.ai_insights (
  id uuid default gen_random_uuid() not null,
  seller_id uuid,
  insight_type character varying(50) not null,
  title character varying(180) not null,
  description text not null,
  priority character varying(20) default 'normal'::character varying not null,
  data_reference jsonb default '{}'::jsonb not null,
  generated_at timestamp with time zone default now() not null,
  expires_at timestamp with time zone,
  is_read boolean default false not null,
  is_dismissed boolean default false not null,
  constraint ai_insights_pkey PRIMARY KEY (id),
  constraint ai_insights_priority_check CHECK (((priority)::text = ANY ((ARRAY['low'::character varying, 'normal'::character varying, 'high'::character varying, 'critical'::character varying])::text[]))),
  constraint ai_insights_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES public.profiles(id) ON DELETE RESTRICT
);

create table if not exists public.audit_logs (
  id uuid default gen_random_uuid() not null,
  user_id uuid,
  action character varying(100) not null,
  entity_type character varying(100) not null,
  entity_id uuid,
  old_data jsonb,
  new_data jsonb,
  ip_address inet,
  created_at timestamp with time zone default now() not null,
  constraint audit_logs_pkey PRIMARY KEY (id),
  constraint audit_logs_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE RESTRICT
);

-- Índices
CREATE INDEX IF NOT EXISTS ai_insights_generated_idx ON public.ai_insights USING btree (generated_at);
CREATE INDEX IF NOT EXISTS ai_insights_seller_idx ON public.ai_insights USING btree (seller_id);
CREATE INDEX IF NOT EXISTS audit_logs_created_idx ON public.audit_logs USING btree (created_at);
CREATE INDEX IF NOT EXISTS audit_logs_entity_idx ON public.audit_logs USING btree (entity_type, entity_id);
CREATE INDEX IF NOT EXISTS audit_logs_user_idx ON public.audit_logs USING btree (user_id);
CREATE UNIQUE INDEX IF NOT EXISTS categories_name_unique_idx ON public.categories USING btree (lower((name)::text));
CREATE INDEX IF NOT EXISTS expenses_date_idx ON public.expenses USING btree (expense_date);
CREATE INDEX IF NOT EXISTS expenses_seller_idx ON public.expenses USING btree (seller_id);
CREATE INDEX IF NOT EXISTS inventory_created_idx ON public.inventory_movements USING btree (created_at);
CREATE INDEX IF NOT EXISTS inventory_product_idx ON public.inventory_movements USING btree (product_id);
CREATE INDEX IF NOT EXISTS inventory_seller_idx ON public.inventory_movements USING btree (seller_id);
CREATE INDEX IF NOT EXISTS monthly_closings_period_idx ON public.monthly_closings USING btree (period_start);
CREATE UNIQUE INDEX IF NOT EXISTS monthly_closings_seller_period_idx ON public.monthly_closings USING btree (seller_id, period_start, period_end);
CREATE INDEX IF NOT EXISTS product_images_product_idx ON public.product_images USING btree (product_id);
CREATE INDEX IF NOT EXISTS products_active_idx ON public.products USING btree (active);
CREATE INDEX IF NOT EXISTS products_category_idx ON public.products USING btree (category_id);
CREATE INDEX IF NOT EXISTS products_seller_idx ON public.products USING btree (seller_id);
CREATE INDEX IF NOT EXISTS sale_items_product_idx ON public.sale_items USING btree (product_id);
CREATE INDEX IF NOT EXISTS sale_items_sale_idx ON public.sale_items USING btree (sale_id);
CREATE INDEX IF NOT EXISTS sales_date_idx ON public.sales USING btree (sale_date);
CREATE INDEX IF NOT EXISTS sales_payment_status_idx ON public.sales USING btree (payment_status);
CREATE INDEX IF NOT EXISTS sales_seller_idx ON public.sales USING btree (seller_id);

-- RLS
alter table public.profiles enable row level security;
alter table public.categories enable row level security;
alter table public.products enable row level security;
alter table public.product_images enable row level security;
alter table public.inventory_movements enable row level security;
alter table public.sales enable row level security;
alter table public.sale_items enable row level security;
alter table public.expenses enable row level security;
alter table public.monthly_closings enable row level security;
alter table public.ai_insights enable row level security;
alter table public.audit_logs enable row level security;

-- Funciones
CREATE OR REPLACE FUNCTION public.current_user_role()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
    SELECT p.role
    FROM public.profiles AS p
    WHERE p.id = (SELECT auth.uid())
    LIMIT 1;
$function$;

CREATE OR REPLACE FUNCTION public.is_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
    SELECT COALESCE(
        public.current_user_role() = 'admin',
        false
    );
$function$;

-- Vista pública de contacto de vendedores
create or replace view public.public_seller_contacts with (security_barrier = true) as
SELECT id,
    full_name,
    whatsapp_number
   FROM profiles
  WHERE active = true AND role::text = 'seller'::text;

-- Políticas
create policy ai_insights_owner_read on public.ai_insights as permissive for select to authenticated
  using (((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()));
create policy ai_insights_owner_update on public.ai_insights as permissive for update to authenticated
  using (((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()))
  with check (((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()));
create policy categories_admin_manage on public.categories as permissive for all to authenticated
  using (is_admin())
  with check (is_admin());
create policy categories_authenticated_read on public.categories as permissive for select to authenticated
  using (((active = true) OR is_admin()));
create policy categories_public_read on public.categories as permissive for select to anon
  using ((active = true));
create policy expenses_owner_manage on public.expenses as permissive for all to authenticated
  using (((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()))
  with check (((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()));
create policy inventory_movements_owner_read on public.inventory_movements as permissive for select to authenticated
  using (((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()));
create policy monthly_closings_owner_read on public.monthly_closings as permissive for select to authenticated
  using (((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()));
create policy product_images_authenticated_manage on public.product_images as permissive for all to authenticated
  using ((EXISTS ( SELECT 1
   FROM products p
  WHERE ((p.id = product_images.product_id) AND ((p.seller_id = ( SELECT auth.uid() AS uid)) OR is_admin())))))
  with check ((EXISTS ( SELECT 1
   FROM products p
  WHERE ((p.id = product_images.product_id) AND ((p.seller_id = ( SELECT auth.uid() AS uid)) OR is_admin())))));
create policy product_images_public_read on public.product_images as permissive for select to anon
  using ((EXISTS ( SELECT 1
   FROM products p
  WHERE ((p.id = product_images.product_id) AND (p.active = true)))));
create policy products_authenticated_read on public.products as permissive for select to authenticated
  using (((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()));
create policy products_owner_manage on public.products as permissive for all to authenticated
  using (((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()))
  with check (((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()));
create policy products_public_catalog on public.products as permissive for select to anon
  using ((active = true));
create policy profiles_authenticated_read on public.profiles as permissive for select to authenticated
  using (((id = ( SELECT auth.uid() AS uid)) OR is_admin()));
create policy profiles_owner_update on public.profiles as permissive for update to authenticated
  using (((id = ( SELECT auth.uid() AS uid)) OR is_admin()))
  with check (((id = ( SELECT auth.uid() AS uid)) OR is_admin()));
create policy sale_items_owner_manage on public.sale_items as permissive for all to authenticated
  using ((EXISTS ( SELECT 1
   FROM sales s
  WHERE ((s.id = sale_items.sale_id) AND ((s.seller_id = ( SELECT auth.uid() AS uid)) OR is_admin())))))
  with check ((EXISTS ( SELECT 1
   FROM sales s
  WHERE ((s.id = sale_items.sale_id) AND ((s.seller_id = ( SELECT auth.uid() AS uid)) OR is_admin())))));
create policy sales_owner_manage on public.sales as permissive for all to authenticated
  using (((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()))
  with check (((seller_id = ( SELECT auth.uid() AS uid)) OR is_admin()));

-- Permisos (GRANT) tal como están en producción
revoke all on all tables in schema public from anon, authenticated;
grant select on public.ai_insights to authenticated;
grant select on public.categories to anon;
grant insert, select, update on public.categories to authenticated;
grant delete, insert, select, update on public.expenses to authenticated;
grant select on public.inventory_movements to authenticated;
grant select on public.monthly_closings to authenticated;
grant select on public.product_images to anon;
grant delete, insert, select, update on public.product_images to authenticated;
grant insert, select, update on public.products to authenticated;
grant select on public.profiles to authenticated;
grant references, select, trigger, truncate on public.public_seller_contacts to anon;
grant references, select, trigger, truncate on public.public_seller_contacts to authenticated;
grant insert, select, update on public.sale_items to authenticated;
grant insert, select, update on public.sales to authenticated;
grant update (is_dismissed, is_read) on public.ai_insights to authenticated;
grant select (active, category_id, created_at, description, featured, id, name, sale_price, seller_id, stock, updated_at) on public.products to anon;
grant update (full_name, phone, whatsapp_number) on public.profiles to authenticated;

-- EXECUTE de funciones (tal como en producción)
revoke execute on function public.current_user_role() from public;
revoke execute on function public.is_admin() from public;
grant execute on function public.current_user_role() to anon, authenticated;
grant execute on function public.is_admin() to anon, authenticated;
