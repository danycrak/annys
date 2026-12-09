-- =============================================================================
-- ANNYS · Datos iniciales (seed)
-- =============================================================================
-- Se puede ejecutar varias veces sin duplicar datos.
--
-- PASO A · Categorías iniciales
insert into public.categories (name, slug, description, icon, sort_order) values
  ('Tecnología',          'tecnologia',          'Electrónica, accesorios tecnológicos y gadgets.', 'cpu',          1),
  ('Bolsos y accesorios', 'bolsos-y-accesorios', 'Bolsos, mochilas, carteras y accesorios.',        'shopping-bag', 2),
  ('Joyería',             'joyeria',             'Joyería y bisutería.',                             'gem',          3)
on conflict (slug) do nothing;

-- PASO B · Roles de Daniel, Any y Even
-- 1. Crea los tres usuarios en Supabase: Authentication → Users → "Add user"
--    (marca "Auto Confirm User"). Al crearse, cada uno recibe un perfil
--    automáticamente, como vendedor INACTIVO.
-- 2. Reemplaza los tres correos de abajo por los reales y ejecuta este bloque.
--    Los correos solo se escriben aquí, en tu computadora; no hace falta compartirlos.
update public.profiles set full_name = 'Daniel', role = 'admin',  active = true
 where lower(email) = lower('CORREO_DE_DANIEL@ejemplo.com');

update public.profiles set full_name = 'Any',    role = 'seller', active = true
 where lower(email) = lower('CORREO_DE_ANY@ejemplo.com');

update public.profiles set full_name = 'Even',   role = 'seller', active = true
 where lower(email) = lower('CORREO_DE_EVEN@ejemplo.com');

-- 3. (Opcional) Números de WhatsApp: solo dígitos con código de país, sin "+".
-- update public.profiles set whatsapp_number = '5939XXXXXXXX' where full_name = 'Daniel';
-- update public.profiles set whatsapp_number = '5939XXXXXXXX' where full_name = 'Any';
-- update public.profiles set whatsapp_number = '5939XXXXXXXX' where full_name = 'Even';

-- Comprobación
select full_name, email, role, active, whatsapp_number from public.profiles order by role, full_name;
