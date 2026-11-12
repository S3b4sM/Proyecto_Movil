-- =====================================================================
-- Rol de recepción: asignar trabajos, caja del día y avisos
-- =====================================================================
-- Ejecutar una vez, después de 20261114090000_agenda_y_notificaciones.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- * pedidos.sastre_id y citas.sastre_id: quién del taller hace el trabajo
--   o atiende la cita (opcional). El sastre ve "Mis trabajos".
-- * cierres_caja: el cierre diario de caja que hace recepción o el admin
--   (totales por medio de pago). El admin lo ve en Finanzas.
-- * Avisos nuevos: al sastre cuando le asignan un pedido o una cita, y a
--   recepción y admin cuando un pedido queda Terminado (listo para
--   entregar).
-- Solo agrega cosas; no borra datos. Se puede ejecutar más de una vez.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Sastre asignado
-- ---------------------------------------------------------------------
alter table public.pedidos
  add column if not exists sastre_id uuid references public.profiles (id) on delete set null;
alter table public.citas
  add column if not exists sastre_id uuid references public.profiles (id) on delete set null;

create index if not exists pedidos_sastre_idx on public.pedidos (sastre_id) where sastre_id is not null;

-- Solo se puede asignar a alguien del mismo taller.
create or replace function public.validar_sastre_asignado()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.sastre_id is not null and not exists (
    select 1 from public.taller_members m
    where m.taller_id = new.taller_id and m.user_id = new.sastre_id
  ) then
    raise exception 'Esa persona no es del taller' using errcode = '22023';
  end if;
  return new;
end;
$$;

drop trigger if exists pedidos_validar_sastre on public.pedidos;
create trigger pedidos_validar_sastre
  before insert or update of sastre_id on public.pedidos
  for each row execute function public.validar_sastre_asignado();

drop trigger if exists citas_validar_sastre on public.citas;
create trigger citas_validar_sastre
  before insert or update of sastre_id on public.citas
  for each row execute function public.validar_sastre_asignado();

-- Recepción y admin del taller (para los avisos de entrega)
create or replace function public.recepcion_del_taller(p_taller_id uuid)
returns uuid[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(array_agg(user_id), '{}') from public.taller_members
  where taller_id = p_taller_id and role in ('admin', 'receptionist');
$$;

revoke execute on function public.recepcion_del_taller(uuid) from anon, public;

create or replace function public.notificar_asignacion()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_cliente text;
begin
  select nombre_completo into v_cliente from public.clientes where id = new.cliente_id;

  if tg_table_name = 'pedidos' then
    if new.sastre_id is not null and new.sastre_id is distinct from old.sastre_id then
      perform public.notificar(array[new.sastre_id], 'pedido', 'Te asignaron un trabajo',
        initcap(left(public.encargo_de(new), 1)) || substr(public.encargo_de(new), 2)
          || ' · ' || coalesce(v_cliente, 'cliente'),
        new.taller_id, new.id);
    end if;
    if new.estado = 'Terminado' and old.estado is distinct from 'Terminado' then
      perform public.notificar(public.recepcion_del_taller(new.taller_id), 'entrega',
        'Prenda lista para entregar',
        initcap(left(public.encargo_de(new), 1)) || substr(public.encargo_de(new), 2)
          || ' · ' || coalesce(v_cliente, 'cliente'),
        new.taller_id, new.id);
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists notificar_asignacion on public.pedidos;
create trigger notificar_asignacion
  after update of sastre_id, estado on public.pedidos
  for each row execute function public.notificar_asignacion();

create or replace function public.notificar_cita_asignada()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_cliente text;
begin
  if new.sastre_id is not null and (tg_op = 'INSERT' or new.sastre_id is distinct from old.sastre_id) then
    select nombre_completo into v_cliente from public.clientes where id = new.cliente_id;
    perform public.notificar(array[new.sastre_id], 'cita', 'Te asignaron una cita',
      coalesce(v_cliente, 'Cliente') || ' · '
        || to_char(new.inicio at time zone 'America/Bogota', 'DD/MM "a las" HH12:MI AM'),
      new.taller_id, new.pedido_id, new.id);
  end if;
  return new;
end;
$$;

drop trigger if exists notificar_cita_asignada on public.citas;
create trigger notificar_cita_asignada
  after insert or update of sastre_id on public.citas
  for each row execute function public.notificar_cita_asignada();

revoke execute on function public.notificar_asignacion() from anon, public;
revoke execute on function public.notificar_cita_asignada() from anon, public;
revoke execute on function public.validar_sastre_asignado() from anon, public;


-- ---------------------------------------------------------------------
-- Cierres de caja
-- ---------------------------------------------------------------------
create table if not exists public.cierres_caja (
  id             uuid primary key default gen_random_uuid(),
  taller_id      uuid not null references public.talleres (id) on delete cascade,
  fecha          date not null,
  total          numeric(12, 2) not null default 0 check (total >= 0),
  efectivo       numeric(12, 2) not null default 0,
  transferencia  numeric(12, 2) not null default 0,
  tarjeta        numeric(12, 2) not null default 0,
  otro           numeric(12, 2) not null default 0,
  cobros         integer not null default 0,
  notas          text check (notas is null or length(notas) <= 300),
  cerrado_por    uuid references public.profiles (id) on delete set null default auth.uid(),
  created_at     timestamptz not null default now(),
  unique (taller_id, fecha)
);

alter table public.cierres_caja enable row level security;
revoke all on public.cierres_caja from anon;

drop policy if exists "cierres_caja: recepción y admin ven" on public.cierres_caja;
create policy "cierres_caja: recepción y admin ven"
  on public.cierres_caja for select to authenticated
  using (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]));

drop policy if exists "cierres_caja: recepción y admin cierran" on public.cierres_caja;
create policy "cierres_caja: recepción y admin cierran"
  on public.cierres_caja for insert to authenticated
  with check (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]));

drop policy if exists "cierres_caja: recepción y admin corrigen" on public.cierres_caja;
create policy "cierres_caja: recepción y admin corrigen"
  on public.cierres_caja for update to authenticated
  using (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]))
  with check (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]));

commit;
