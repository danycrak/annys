-- =============================================================================
-- ANNYS · Auditoría Fase 2 · Etapa 1 · INSPECCIÓN DE SOLO LECTURA
-- =============================================================================
-- Esta consulta NO modifica nada: solo lee el catálogo de PostgreSQL.
-- No lee contraseñas, tokens ni datos de auth.users; de los perfiles solo
-- devuelve id, rol, estado y si tienen WhatsApp (sin correos ni teléfonos).
--
-- Cómo usarla:
--   1. Supabase → SQL Editor → New query → pega TODO este archivo → Run.
--   2. El resultado es UNA celda llamada "inventario" con un JSON grande.
--   3. Copia el valor completo de esa celda (clic en la celda → copiar, o
--      "Export" → "Copy as JSON") y pégalo en VS Code en un archivo nuevo:
--        supabase/auditoria/resultado_inspeccion.json
--   4. Guarda el archivo y avísame.
-- =============================================================================

with
tablas as (
  select c.oid, c.relname
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind in ('r', 'p')
),
columnas as (
  select jsonb_object_agg(t.relname, (
    select jsonb_agg(jsonb_build_object(
      'col', a.attname,
      'tipo', format_type(a.atttypid, a.atttypmod),
      'not_null', a.attnotnull,
      'default', pg_get_expr(d.adbin, d.adrelid),
      'generada', nullif(a.attgenerated::text, ''),
      'identity', nullif(a.attidentity::text, '')
    ) order by a.attnum)
    from pg_attribute a
    left join pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
    where a.attrelid = t.oid and a.attnum > 0 and not a.attisdropped
  )) as v
  from tablas t
),
restricciones as (
  select jsonb_agg(jsonb_build_object(
    'tabla', c.conrelid::regclass::text,
    'nombre', c.conname,
    'tipo', c.contype,
    'def', pg_get_constraintdef(c.oid)
  ) order by c.conrelid::regclass::text, c.contype, c.conname) as v
  from pg_constraint c join pg_namespace n on n.oid = c.connamespace
  where n.nspname = 'public'
),
indices as (
  select jsonb_agg(jsonb_build_object('tabla', tablename, 'nombre', indexname, 'def', indexdef)
                   order by tablename, indexname) as v
  from pg_indexes where schemaname = 'public'
),
rls as (
  select jsonb_agg(jsonb_build_object('tabla', c.relname, 'rls', c.relrowsecurity, 'force_rls', c.relforcerowsecurity,
                                      'dueno', pg_get_userbyid(c.relowner))
                   order by c.relname) as v
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind in ('r', 'p')
),
politicas as (
  select jsonb_agg(jsonb_build_object(
    'esquema', schemaname, 'tabla', tablename, 'nombre', policyname, 'permisiva', permissive,
    'roles', roles, 'comando', cmd, 'using', qual, 'with_check', with_check
  ) order by schemaname, tablename, policyname) as v
  from pg_policies where schemaname in ('public', 'storage')
),
funciones as (
  select jsonb_agg(jsonb_build_object(
    'nombre', p.proname,
    'args', pg_get_function_identity_arguments(p.oid),
    'retorna', pg_get_function_result(p.oid),
    'security_definer', p.prosecdef,
    'volatilidad', p.provolatile,
    'config', p.proconfig,
    'acl', p.proacl::text,
    'dueno', pg_get_userbyid(p.proowner),
    'definicion', case when p.prokind = 'f' then pg_get_functiondef(p.oid) end
  ) order by p.proname) as v
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public'
),
disparadores as (
  select jsonb_agg(jsonb_build_object(
    'esquema', n.nspname, 'tabla', c.relname, 'nombre', t.tgname,
    'activo', t.tgenabled, 'def', pg_get_triggerdef(t.oid)
  ) order by n.nspname, c.relname, t.tgname) as v
  from pg_trigger t
  join pg_class c on c.oid = t.tgrelid
  join pg_namespace n on n.oid = c.relnamespace
  where not t.tgisinternal and (n.nspname = 'public' or (n.nspname = 'auth' and c.relname = 'users')
                                or (n.nspname = 'storage' and c.relname = 'objects' and t.tgname not like 'update_%'))
),
vistas as (
  select jsonb_agg(jsonb_build_object(
    'nombre', c.relname, 'tipo', c.relkind, 'opciones', c.reloptions,
    'dueno', pg_get_userbyid(c.relowner), 'acl', c.relacl::text,
    'def', pg_get_viewdef(c.oid, true)
  ) order by c.relname) as v
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind in ('v', 'm')
),
permisos_tablas as (
  select jsonb_agg(jsonb_build_object('tabla', table_name, 'rol', grantee, 'privilegio', privilege_type)
                   order by table_name, grantee, privilege_type) as v
  from information_schema.role_table_grants
  where table_schema = 'public' and grantee in ('anon', 'authenticated', 'public', 'PUBLIC')
),
permisos_columnas as (
  select jsonb_agg(jsonb_build_object('tabla', table_name, 'columna', column_name, 'rol', grantee, 'privilegio', privilege_type)
                   order by table_name, column_name, grantee) as v
  from information_schema.column_privileges cp
  where table_schema = 'public' and grantee in ('anon', 'authenticated')
    and not exists (select 1 from information_schema.role_table_grants g
                    where g.table_schema = cp.table_schema and g.table_name = cp.table_name
                      and g.grantee = cp.grantee and g.privilege_type = cp.privilege_type)
),
tipos as (
  select jsonb_agg(jsonb_build_object('tipo', t.typname,
                   'valores', (select jsonb_agg(e.enumlabel order by e.enumsortorder) from pg_enum e where e.enumtypid = t.oid))
                   order by t.typname) as v
  from pg_type t join pg_namespace n on n.oid = t.typnamespace
  where n.nspname = 'public' and t.typtype = 'e'
),
secuencias as (
  select jsonb_agg(c.relname order by c.relname) as v
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'S'
),
conteos as (
  select jsonb_object_agg(t.relname,
    (xpath('/row/n/text()', query_to_xml(format('select count(*) as n from public.%I', t.relname), false, true, '')))[1]::text::int
  ) as v
  from tablas t
),
perfiles as (
  select jsonb_agg(jsonb_build_object(
    'id', p.id,
    'rol', to_jsonb(p) ->> 'role',
    'activo', to_jsonb(p) -> 'active',
    'nombre', to_jsonb(p) ->> 'full_name',
    'tiene_whatsapp', (to_jsonb(p) ->> 'whatsapp_number') is not null,
    'usuario_auth_existe', exists (select 1 from auth.users u where u.id = p.id)
  )) as v
  from public.profiles p
),
categorias as (
  select jsonb_agg(to_jsonb(c) - 'description' order by to_jsonb(c) ->> 'name') as v
  from public.categories c
),
storage_info as (
  select jsonb_build_object(
    'buckets', (select jsonb_agg(jsonb_build_object('id', id, 'public', public, 'file_size_limit', file_size_limit,
                                                    'allowed_mime_types', allowed_mime_types))
                from storage.buckets),
    'objetos_por_bucket', (select jsonb_object_agg(bucket_id, n)
                           from (select bucket_id, count(*) n from storage.objects group by bucket_id) x)
  ) as v
),
migraciones as (
  select case when to_regclass('supabase_migrations.schema_migrations') is not null then
    query_to_xml('select version, name from supabase_migrations.schema_migrations order by version', false, true, '')::text
  end as v
),
auth_config as (
  select jsonb_build_object(
    'usuarios_auth', (select count(*) from auth.users),
    'usuarios_sin_perfil', (select count(*) from auth.users u where not exists (select 1 from public.profiles p where p.id = u.id)),
    'perfiles_sin_usuario', (select count(*) from public.profiles p where not exists (select 1 from auth.users u where u.id = p.id))
  ) as v
)
select jsonb_build_object(
  'generado', now(),
  'version_postgres', current_setting('server_version'),
  'tablas_columnas', (select v from columnas),
  'restricciones', (select v from restricciones),
  'indices', (select v from indices),
  'rls', (select v from rls),
  'politicas', (select v from politicas),
  'funciones', (select v from funciones),
  'triggers', (select v from disparadores),
  'vistas', (select v from vistas),
  'permisos_tablas', (select v from permisos_tablas),
  'permisos_columnas_extra', (select v from permisos_columnas),
  'enums', (select v from tipos),
  'secuencias', (select v from secuencias),
  'conteo_filas', (select v from conteos),
  'perfiles', (select v from perfiles),
  'categorias', (select v from categorias),
  'storage', (select v from storage_info),
  'migraciones_cli', (select v from migraciones),
  'auth', (select v from auth_config)
) as inventario;
