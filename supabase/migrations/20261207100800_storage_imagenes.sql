-- =============================================================================
-- ANNYS · Corrección P05 · Bucket product-images y sus políticas
-- Ruta obligatoria de cada archivo: {seller_id}/{product_id}/{nombre}.{jpg|png|webp}
-- =============================================================================

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-images', 'product-images', true, 5242880,
        array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

-- ¿El usuario actual puede gestionar el archivo con esta ruta?
create or replace function public.can_manage_product_image(p_name text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_seller text := split_part(coalesce(p_name, ''), '/', 1);
  v_product text := split_part(coalesce(p_name, ''), '/', 2);
  v_uuid constant text := '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$';
begin
  if (select auth.uid()) is null or not public.is_active_user() then
    return false;
  end if;
  if v_seller !~ v_uuid or v_product !~ v_uuid or split_part(p_name, '/', 3) = '' then
    return false;
  end if;
  return exists (
    select 1 from public.products p
    where p.id = v_product::uuid
      and p.seller_id = v_seller::uuid
      and (p.seller_id = (select auth.uid()) or public.is_admin())
  );
end;
$$;

revoke execute on function public.can_manage_product_image(text) from public, anon;
grant execute on function public.can_manage_product_image(text) to authenticated;

drop policy if exists product_images_storage_select on storage.objects;
create policy product_images_storage_select on storage.objects
  for select to authenticated
  using (bucket_id = 'product-images' and public.can_manage_product_image(name));

drop policy if exists product_images_storage_insert on storage.objects;
create policy product_images_storage_insert on storage.objects
  for insert to authenticated
  with check (bucket_id = 'product-images' and public.can_manage_product_image(name));

drop policy if exists product_images_storage_update on storage.objects;
create policy product_images_storage_update on storage.objects
  for update to authenticated
  using (bucket_id = 'product-images' and public.can_manage_product_image(name))
  with check (bucket_id = 'product-images' and public.can_manage_product_image(name));

drop policy if exists product_images_storage_delete on storage.objects;
create policy product_images_storage_delete on storage.objects
  for delete to authenticated
  using (bucket_id = 'product-images' and public.can_manage_product_image(name));
