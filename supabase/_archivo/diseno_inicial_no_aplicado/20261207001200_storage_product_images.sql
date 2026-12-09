-- =============================================================================
-- ANNYS · Migración 12 · Supabase Storage: bucket product-images
-- =============================================================================
-- Ruta obligatoria de cada archivo:  {seller_id}/{product_id}/{nombre-archivo}
--   ej.: 3f1c...e9/8a2b...41/frente.webp
-- · Lectura: bucket público → las fotos se muestran con su URL pública.
-- · Subir, reemplazar o borrar: solo el dueño del producto o el administrador.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'product-images',
  'product-images',
  true,
  5242880, -- 5 MB
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- ¿Puede el usuario actual administrar este archivo según su ruta?
create or replace function public.can_manage_product_image(p_object_name text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_parts text[] := string_to_array(p_object_name, '/');
  v_seller uuid;
  v_product uuid;
begin
  if auth.uid() is null or not public.is_active_user() or array_length(v_parts, 1) <> 3
     or coalesce(v_parts[3], '') = '' then
    return false;
  end if;
  begin
    v_seller := v_parts[1]::uuid;
    v_product := v_parts[2]::uuid;
  exception when invalid_text_representation then
    return false;
  end;
  return exists (
    select 1 from public.products p
    where p.id = v_product
      and p.seller_id = v_seller
      and (p.seller_id = auth.uid() or public.is_admin())
  );
end;
$$;

revoke execute on function public.can_manage_product_image(text) from public, anon;
grant execute on function public.can_manage_product_image(text) to authenticated;

create policy "product_images_select_own"
  on storage.objects for select to authenticated
  using (bucket_id = 'product-images' and public.can_manage_product_image(name));

create policy "product_images_insert_own"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'product-images' and public.can_manage_product_image(name));

create policy "product_images_update_own"
  on storage.objects for update to authenticated
  using (bucket_id = 'product-images' and public.can_manage_product_image(name))
  with check (bucket_id = 'product-images' and public.can_manage_product_image(name));

create policy "product_images_delete_own"
  on storage.objects for delete to authenticated
  using (bucket_id = 'product-images' and public.can_manage_product_image(name));
