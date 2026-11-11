-- =====================================================================
-- Días mínimos de anticipación de cada taller
-- =====================================================================
-- Ejecutar una vez, después de 20261111090000_resenas.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- * talleres.dias_anticipacion: con cuántos días como mínimo se puede
--   pedir una prenda (0 = desde hoy). Lo cambia el personal en Mi Negocio.
-- * La fecha de entrega de un pedido no puede ser antes de hoy + esos
--   días (hora de Colombia). Se revisa al crear el pedido y cuando cambia
--   su fecha; las fechas que ya tenían los pedidos no se tocan.
-- Solo agrega cosas; no borra datos. Se puede ejecutar más de una vez.
-- =====================================================================

begin;

alter table public.talleres
  add column if not exists dias_anticipacion smallint not null default 0;

do $$
begin
  if not exists (select 1 from pg_constraint
                 where conname = 'talleres_dias_anticipacion_rango') then
    alter table public.talleres
      add constraint talleres_dias_anticipacion_rango
      check (dias_anticipacion between 0 and 90);
  end if;
end $$;

-- Primer día que se puede elegir como entrega en un taller.
create or replace function public.primera_fecha_entrega(p_taller_id uuid)
returns date
language sql
stable
security definer
set search_path = ''
as $$
  select (now() at time zone 'America/Bogota')::date + coalesce(t.dias_anticipacion, 0)
  from public.talleres t
  where t.id = p_taller_id;
$$;

revoke execute on function public.primera_fecha_entrega(uuid) from anon, public;
grant execute on function public.primera_fecha_entrega(uuid) to authenticated, service_role;

create or replace function public.pedidos_validar_anticipacion()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_minima date;
  v_dias smallint;
begin
  if new.fecha_entrega is null then
    return new;
  end if;
  -- Al editar, solo si cambió la fecha (las fechas viejas se conservan)
  if tg_op = 'UPDATE' and new.fecha_entrega is not distinct from old.fecha_entrega then
    return new;
  end if;

  v_minima := public.primera_fecha_entrega(new.taller_id);
  if v_minima is not null and new.fecha_entrega < v_minima then
    select dias_anticipacion into v_dias from public.talleres where id = new.taller_id;
    raise exception 'Este taller trabaja con mínimo % días de anticipación: la entrega puede ser desde el %',
      v_dias, to_char(v_minima, 'DD/MM/YYYY')
      using errcode = '22023';
  end if;
  return new;
end;
$$;

drop trigger if exists pedidos_validar_anticipacion on public.pedidos;
create trigger pedidos_validar_anticipacion
  before insert or update of fecha_entrega on public.pedidos
  for each row execute function public.pedidos_validar_anticipacion();

commit;
