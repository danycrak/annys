-- =============================================================================
-- ANNYS · Datos iniciales (seed) · estructura real de producción
-- =============================================================================
-- Se puede ejecutar varias veces sin duplicar datos. No toca usuarios, roles
-- ni contraseñas: Daniel (admin), Any y Even (seller) ya existen.

-- PASO A · Categorías iniciales (P06). Solo se insertan si no existen
-- (la base tiene un índice único sobre lower(name)).
insert into public.categories (name, description, icon)
select v.name, v.description, v.icon
from (values
  ('Tecnología',          'Electrónica, accesorios tecnológicos y gadgets.', 'cpu'),
  ('Bolsos y accesorios', 'Bolsos, mochilas, carteras y accesorios.',        'shopping-bag'),
  ('Joyería',             'Joyería y bisutería.',                             'gem')
) as v(name, description, icon)
where not exists (select 1 from public.categories c where lower(c.name) = lower(v.name));

-- PASO B · (Opcional, P17) Números de WhatsApp para el botón de contacto.
-- Solo dígitos con código de país, sin "+" ni espacios. Quita los "--" y
-- reemplaza las X para ejecutarlo. Los identificadores son los de tu base.
 update public.profiles set whatsapp_number = '593995177974' where id = 'f5b94f30-77db-4d0d-995d-658fe1fdf20e'; -- Daniel
 update public.profiles set whatsapp_number = '593998176762' where id = '21e7b300-b488-4f63-8dcf-5a90f886abca'; -- Any
 update public.profiles set whatsapp_number = '593984410791' where id = '5b7e6b1a-4ff0-4977-b00d-830da40d568b'; -- Even
