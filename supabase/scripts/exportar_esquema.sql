-- Exporta el esquema completo de la base de datos de Modistapp en un solo JSON.
-- Uso: Supabase Dashboard -> SQL Editor -> pegar y ejecutar.
-- Es de solo lectura: no modifica nada.
select jsonb_pretty(jsonb_build_object(

  -- Tablas con sus columnas, tipos, nulos, valores por defecto y si tienen RLS
  'tablas', (
    select jsonb_agg(jsonb_build_object(
      'tabla', c.relname,
      'rls', c.relrowsecurity,
      'columnas', (
        select jsonb_agg(jsonb_build_object(
          'nombre', a.attname,
          'tipo', format_type(a.atttypid, a.atttypmod),
          'not_null', a.attnotnull,
          'default', pg_get_expr(d.adbin, d.adrelid)
        ) order by a.attnum)
        from pg_attribute a
        left join pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
        where a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped
      )
    ) order by c.relname)
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r'
  ),

  -- Llaves primarias, foráneas, unique y checks
  'restricciones', (
    select jsonb_agg(jsonb_build_object(
      'tabla', conrelid::regclass::text,
      'nombre', conname,
      'definicion', pg_get_constraintdef(oid)
    ) order by conrelid::regclass::text, conname)
    from pg_constraint
    where connamespace = 'public'::regnamespace
  ),

  'indices', (
    select jsonb_agg(jsonb_build_object('tabla', tablename, 'definicion', indexdef)
      order by tablename, indexname)
    from pg_indexes where schemaname = 'public'
  ),

  'tipos_enum', (
    select jsonb_agg(jsonb_build_object(
      'tipo', t.typname,
      'valores', (select jsonb_agg(e.enumlabel order by e.enumsortorder)
                  from pg_enum e where e.enumtypid = t.oid)
    ))
    from pg_type t
    where t.typnamespace = 'public'::regnamespace and t.typtype = 'e'
  ),

  'politicas_rls', (
    select jsonb_agg(jsonb_build_object(
      'tabla', tablename, 'nombre', policyname, 'comando', cmd,
      'roles', roles, 'using', qual, 'with_check', with_check
    ) order by tablename, policyname)
    from pg_policies where schemaname in ('public', 'storage')
  ),

  'funciones', (
    select jsonb_agg(jsonb_build_object(
      'nombre', p.proname,
      'definicion', pg_get_functiondef(p.oid)
    ) order by p.proname)
    from pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.prokind = 'f'
  ),

  -- Incluye triggers sobre auth.users (p. ej. crear el perfil al registrarse)
  'triggers', (
    select jsonb_agg(jsonb_build_object(
      'tabla', tgrelid::regclass::text,
      'nombre', tgname,
      'definicion', pg_get_triggerdef(oid)
    ) order by tgrelid::regclass::text, tgname)
    from pg_trigger
    where not tgisinternal
      and tgrelid in (
        select c.oid from pg_class c join pg_namespace n on n.oid = c.relnamespace
        where n.nspname in ('public', 'auth')
      )
  ),

  'buckets_storage', (
    select jsonb_agg(jsonb_build_object('id', id, 'publico', public))
    from storage.buckets
  )

)) as esquema;
