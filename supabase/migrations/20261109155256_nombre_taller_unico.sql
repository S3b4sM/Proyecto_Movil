begin;
create unique index talleres_nombre_unico_idx
on public.talleres (lower(regexp_replace(btrim(name), '\s+', ' ', 'g')));

-- Consulta pública de disponibilidad: solo devuelve un booleano, sin datos de cuentas.
create function public.nombre_taller_disponible(p_nombre text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select length(btrim(coalesce(p_nombre,''))) > 0 and not exists (
    select 1 from public.talleres
    where lower(regexp_replace(btrim(name), '\s+', ' ', 'g')) =
          lower(regexp_replace(btrim(p_nombre), '\s+', ' ', 'g'))
  );
$$;
revoke all on function public.nombre_taller_disponible(text) from public;
grant execute on function public.nombre_taller_disponible(text) to anon, authenticated;
commit;
