-- =============================================================================
-- ANNYS · Correcciones P02 (parte), P15 y P16 · Integridad de inventario e imágenes
-- Incremental e idempotente. Las tablas afectadas estaban vacías en la auditoría.
-- =============================================================================

-- P15 · El movimiento debe cuadrar: stock nuevo = anterior ± cantidad según el tipo.
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'inventory_movements_stock_math_check'
                   and conrelid = 'public.inventory_movements'::regclass) then
    alter table public.inventory_movements add constraint inventory_movements_stock_math_check check (
      (movement_type in ('entry', 'return') and new_stock = previous_stock + quantity)
      or (movement_type in ('exit', 'sale') and new_stock = previous_stock - quantity)
      or (movement_type = 'adjustment' and abs(new_stock - previous_stock) = quantity)
    );
  end if;
end;
$$;

-- P16 · Una sola foto principal por producto y rutas de archivo únicas.
create unique index if not exists product_images_one_primary_idx
  on public.product_images (product_id) where is_primary;
create unique index if not exists product_images_storage_path_key
  on public.product_images (storage_path);

-- P02 · El stock y el dueño del producto ya no se editan directamente.
-- Antes: UPDATE en toda la tabla. Ahora: UPDATE solo en columnas editables.
-- El stock cambia únicamente con adjust_inventory(), create_sale() y return_sale().
revoke update on public.products from authenticated;
grant update (category_id, name, description, cost_price, sale_price, minimum_stock, active, featured)
  on public.products to authenticated;

-- Stock inicial al crear un producto: queda registrado como movimiento de entrada.
create or replace function public.log_initial_stock()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.stock > 0 then
    insert into public.inventory_movements
      (product_id, seller_id, movement_type, quantity, previous_stock, new_stock, description)
    values
      (new.id, new.seller_id, 'entry', new.stock, 0, new.stock, 'Stock inicial al crear el producto');
  end if;
  return new;
end;
$$;

revoke execute on function public.log_initial_stock() from public, anon, authenticated;

drop trigger if exists products_log_initial_stock on public.products;
create trigger products_log_initial_stock
  after insert on public.products
  for each row execute function public.log_initial_stock();
