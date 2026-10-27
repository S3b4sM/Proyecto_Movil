-- =====================================================================
-- Chat entre el personal del taller y sus clientes
-- =====================================================================
-- Ejecutar una vez, después de 20261026120000_esquema_inicial.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- Una conversación por (taller, cliente). Cualquier miembro del taller
-- habla en nombre del taller; el cliente participa si tiene cuenta
-- enlazada (clientes.perfil_id).
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Tablas
-- ---------------------------------------------------------------------
create table public.conversaciones (
  id                 uuid primary key default gen_random_uuid(),
  taller_id          uuid not null references public.talleres (id) on delete cascade,
  cliente_id         uuid not null,
  ultimo_mensaje     text,
  ultimo_mensaje_at  timestamptz,
  no_leidos_taller   integer not null default 0 check (no_leidos_taller >= 0),
  no_leidos_cliente  integer not null default 0 check (no_leidos_cliente >= 0),
  created_at         timestamptz not null default now(),
  unique (taller_id, cliente_id),
  unique (id, taller_id),
  foreign key (cliente_id, taller_id)
    references public.clientes (id, taller_id) on delete cascade
);

create index conversaciones_taller_reciente_idx
  on public.conversaciones (taller_id, ultimo_mensaje_at desc nulls last);

create table public.mensajes (
  id               uuid primary key default gen_random_uuid(),
  conversacion_id  uuid not null,
  taller_id        uuid not null,
  autor_id         uuid references public.profiles (id) on delete set null,
  de_taller        boolean not null default true,
  contenido        text not null check (length(trim(contenido)) between 1 and 2000),
  created_at       timestamptz not null default now(),
  foreign key (conversacion_id, taller_id)
    references public.conversaciones (id, taller_id) on delete cascade
);

create index mensajes_conversacion_idx
  on public.mensajes (conversacion_id, created_at);


-- ---------------------------------------------------------------------
-- Autorización
-- ---------------------------------------------------------------------
-- ¿La conversación es del cliente enlazado al usuario actual?
create function public.es_mi_conversacion(p_conversacion_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.conversaciones cv
    join public.clientes c on c.id = cv.cliente_id
    where cv.id = p_conversacion_id and c.perfil_id = auth.uid()
  );
$$;


-- ---------------------------------------------------------------------
-- Triggers de mensajes
-- ---------------------------------------------------------------------
-- El servidor decide autor, lado y hora: el cliente de la app no puede
-- hacerse pasar por el taller ni cambiar la fecha.
create function public.mensajes_antes_de_insertar()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.autor_id := auth.uid();
  new.de_taller := public.es_miembro(new.taller_id);
  new.contenido := trim(new.contenido);
  new.created_at := now();
  return new;
end;
$$;

create trigger mensajes_antes_de_insertar
  before insert on public.mensajes
  for each row execute function public.mensajes_antes_de_insertar();

-- Actualiza el resumen de la conversación y los contadores de no leídos.
create function public.mensajes_actualizar_conversacion()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.conversaciones
  set ultimo_mensaje    = left(new.contenido, 200),
      ultimo_mensaje_at = new.created_at,
      no_leidos_cliente = no_leidos_cliente + case when new.de_taller then 1 else 0 end,
      no_leidos_taller  = no_leidos_taller  + case when new.de_taller then 0 else 1 end
  where id = new.conversacion_id;
  return new;
end;
$$;

create trigger mensajes_actualizar_conversacion
  after insert on public.mensajes
  for each row execute function public.mensajes_actualizar_conversacion();


-- ---------------------------------------------------------------------
-- RPC: marcar una conversación como leída por el lado de quien llama
-- ---------------------------------------------------------------------
create function public.marcar_conversacion_leida(p_conversacion_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_taller_id uuid;
begin
  select taller_id into v_taller_id
  from public.conversaciones where id = p_conversacion_id;

  if v_taller_id is not null and public.es_miembro(v_taller_id) then
    update public.conversaciones set no_leidos_taller = 0
    where id = p_conversacion_id;
  elsif public.es_mi_conversacion(p_conversacion_id) then
    update public.conversaciones set no_leidos_cliente = 0
    where id = p_conversacion_id;
  else
    raise exception 'No tienes acceso a esta conversación' using errcode = '42501';
  end if;
end;
$$;


-- ---------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------
alter table public.conversaciones enable row level security;
alter table public.mensajes       enable row level security;

-- Los contadores y el último mensaje solo cambian por triggers/RPC:
-- no hay política de UPDATE.
create policy "conversaciones: el personal y el cliente ven la suya"
  on public.conversaciones for select to authenticated
  using (public.es_miembro(taller_id) or public.es_mi_cliente(cliente_id));

create policy "conversaciones: el personal o el cliente la inician"
  on public.conversaciones for insert to authenticated
  with check (public.es_miembro(taller_id) or public.es_mi_cliente(cliente_id));

create policy "conversaciones: admin o recepción elimina"
  on public.conversaciones for delete to authenticated
  using (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]));

create policy "mensajes: participantes ven"
  on public.mensajes for select to authenticated
  using (public.es_miembro(taller_id) or public.es_mi_conversacion(conversacion_id));

create policy "mensajes: participantes escriben"
  on public.mensajes for insert to authenticated
  with check (public.es_miembro(taller_id) or public.es_mi_conversacion(conversacion_id));

revoke all on public.conversaciones, public.mensajes from anon;
revoke execute on function public.es_mi_conversacion(uuid) from anon, public;
revoke execute on function public.marcar_conversacion_leida(uuid) from anon, public;
revoke execute on function public.mensajes_antes_de_insertar() from anon, public;
revoke execute on function public.mensajes_actualizar_conversacion() from anon, public;
grant execute on function public.es_mi_conversacion(uuid) to authenticated, service_role;
grant execute on function public.marcar_conversacion_leida(uuid) to authenticated, service_role;


-- ---------------------------------------------------------------------
-- Realtime: la app recibe mensajes y cambios de conversaciones al
-- instante (respetando RLS).
-- ---------------------------------------------------------------------
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.conversaciones, public.mensajes;
  end if;
end $$;

commit;
