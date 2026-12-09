-- =============================================================================
-- ANNYS · Fase 3 · P3-01 · Teléfono y WhatsApp solo con dígitos
-- Formato: solo dígitos, de 8 a 15 (con código de país, sin "+" ni espacios),
-- o vacío (null). Incremental e idempotente. No modifica datos.
-- =============================================================================

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'profiles_phone_format_check'
                   and conrelid = 'public.profiles'::regclass) then
    alter table public.profiles add constraint profiles_phone_format_check
      check (phone is null or phone ~ '^[0-9]{8,15}$') not valid;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'profiles_whatsapp_format_check'
                   and conrelid = 'public.profiles'::regclass) then
    alter table public.profiles add constraint profiles_whatsapp_format_check
      check (whatsapp_number is null or whatsapp_number ~ '^[0-9]{8,15}$') not valid;
  end if;
end;
$$;

-- Si los datos guardados ya cumplen el formato, la restricción queda validada por completo.
-- Si alguno no cumple, se avisa y no se cambia nada (se corrige desde el perfil).
do $$
begin
  begin
    alter table public.profiles validate constraint profiles_phone_format_check;
  exception when check_violation then
    raise notice 'Hay teléfonos con formato antiguo; corrígelos desde el perfil.';
  end;
  begin
    alter table public.profiles validate constraint profiles_whatsapp_format_check;
  exception when check_violation then
    raise notice 'Hay números de WhatsApp con formato antiguo; corrígelos desde el perfil.';
  end;
end;
$$;

-- Comprobación: ambas filas deben decir validada = true.
select conname as restriccion, convalidated as validada
from pg_constraint
where conrelid = 'public.profiles'::regclass
  and conname in ('profiles_phone_format_check', 'profiles_whatsapp_format_check');
