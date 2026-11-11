-- =====================================================================
-- Agenda de citas y notificaciones en tiempo real
-- =====================================================================
-- Ejecutar una vez, después de 20261113090000_cliente_se_une_a_taller.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- * citas: toma de medidas, pruebas y entregas del taller con un cliente.
--   El taller las agenda (confirmadas) y el cliente las pide desde el
--   perfil del taller (solicitadas, RPC solicitar_cita).
-- * notificaciones: una por usuario. Las crean triggers cuando pasa algo:
--   solicitud o pedido nuevo, cambio de estado o de fecha de entrega,
--   mensaje nuevo, reseña recibida y movimientos de citas. Nunca se
--   notifica a quien hizo la acción.
-- * Ambas tablas van en Realtime (la campana se actualiza sola).
-- Solo agrega cosas; no borra datos. Se puede ejecutar más de una vez.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Citas
-- ---------------------------------------------------------------------
create table if not exists public.citas (
  id            uuid primary key default gen_random_uuid(),
  taller_id     uuid not null references public.talleres (id) on delete cascade,
  cliente_id    uuid not null references public.clientes (id) on delete cascade,
  pedido_id     uuid references public.pedidos (id) on delete set null,
  tipo          text not null default 'medidas'
                check (tipo in ('medidas', 'prueba', 'entrega', 'otra')),
  inicio        timestamptz not null,
  duracion_min  smallint not null default 30 check (duracion_min between 10 and 480),
  notas         text check (notas is null or length(notas) <= 500),
  estado        text not null default 'confirmada'
                check (estado in ('solicitada', 'confirmada', 'realizada', 'cancelada')),
  creada_por    text not null default 'taller' check (creada_por in ('taller', 'cliente')),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create index if not exists citas_taller_inicio_idx on public.citas (taller_id, inicio);
create index if not exists citas_cliente_idx on public.citas (cliente_id, inicio);

-- El taller agenda citas confirmadas; un cliente que no es del taller solo
-- puede cancelar las suyas (no cambia hora, tipo ni nada más).
create or replace function public.citas_antes_de_guardar()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  if tg_op = 'INSERT' then
    if public.es_miembro(new.taller_id) then
      new.creada_por := 'taller';
    else
      new.creada_por := 'cliente';
      new.estado := 'solicitada';
    end if;
    return new;
  end if;

  if not public.es_miembro(old.taller_id) then
    if new.estado <> 'cancelada'
       or new.inicio is distinct from old.inicio
       or new.tipo is distinct from old.tipo
       or new.taller_id is distinct from old.taller_id
       or new.cliente_id is distinct from old.cliente_id then
      raise exception 'Solo puedes cancelar tu cita' using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists citas_antes_de_guardar on public.citas;
create trigger citas_antes_de_guardar
  before insert or update on public.citas
  for each row execute function public.citas_antes_de_guardar();

alter table public.citas enable row level security;
revoke all on public.citas from anon;

drop policy if exists "citas: el taller y el cliente ven" on public.citas;
create policy "citas: el taller y el cliente ven"
  on public.citas for select to authenticated
  using (public.es_miembro(taller_id) or public.es_mi_cliente(cliente_id));

drop policy if exists "citas: el taller agenda" on public.citas;
create policy "citas: el taller agenda"
  on public.citas for insert to authenticated
  with check (public.es_miembro(taller_id));

drop policy if exists "citas: el taller y el cliente actualizan" on public.citas;
create policy "citas: el taller y el cliente actualizan"
  on public.citas for update to authenticated
  using (public.es_miembro(taller_id) or public.es_mi_cliente(cliente_id))
  with check (public.es_miembro(taller_id) or public.es_mi_cliente(cliente_id));

drop policy if exists "citas: el taller elimina" on public.citas;
create policy "citas: el taller elimina"
  on public.citas for delete to authenticated
  using (public.es_miembro(taller_id));

-- El cliente pide una cita a cualquier taller (queda "solicitada").
create or replace function public.solicitar_cita(
  p_taller_id uuid,
  p_inicio timestamptz,
  p_tipo text default 'medidas',
  p_notas text default null
)
returns public.citas
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_cita public.citas;
begin
  if p_inicio < now() then
    raise exception 'Elige una fecha y hora futuras' using errcode = '22023';
  end if;
  insert into public.citas (taller_id, cliente_id, tipo, inicio, notas, estado, creada_por)
  values (p_taller_id, public.mi_registro_en_taller(p_taller_id), coalesce(p_tipo, 'medidas'),
          p_inicio, nullif(trim(coalesce(p_notas, '')), ''), 'solicitada', 'cliente')
  returning * into v_cita;
  return v_cita;
end;
$$;

revoke execute on function public.solicitar_cita(uuid, timestamptz, text, text) from anon, public;
grant execute on function public.solicitar_cita(uuid, timestamptz, text, text) to authenticated, service_role;


-- ---------------------------------------------------------------------
-- Notificaciones
-- ---------------------------------------------------------------------
create table if not exists public.notificaciones (
  id               uuid primary key default gen_random_uuid(),
  usuario_id       uuid not null references auth.users (id) on delete cascade,
  -- solicitud | pedido | estado | entrega | mensaje | resena | cita
  tipo             text not null,
  titulo           text not null,
  cuerpo           text not null default '',
  taller_id        uuid references public.talleres (id) on delete cascade,
  pedido_id        uuid references public.pedidos (id) on delete cascade,
  cita_id          uuid references public.citas (id) on delete cascade,
  conversacion_id  uuid references public.conversaciones (id) on delete cascade,
  leida            boolean not null default false,
  created_at       timestamptz not null default now()
);

create index if not exists notificaciones_usuario_idx
  on public.notificaciones (usuario_id, created_at desc);

alter table public.notificaciones enable row level security;
revoke all on public.notificaciones from anon;
revoke insert on public.notificaciones from authenticated;

drop policy if exists "notificaciones: cada uno ve las suyas" on public.notificaciones;
create policy "notificaciones: cada uno ve las suyas"
  on public.notificaciones for select to authenticated
  using (usuario_id = (select auth.uid()));

drop policy if exists "notificaciones: cada uno marca las suyas" on public.notificaciones;
create policy "notificaciones: cada uno marca las suyas"
  on public.notificaciones for update to authenticated
  using (usuario_id = (select auth.uid()))
  with check (usuario_id = (select auth.uid()));

drop policy if exists "notificaciones: cada uno borra las suyas" on public.notificaciones;
create policy "notificaciones: cada uno borra las suyas"
  on public.notificaciones for delete to authenticated
  using (usuario_id = (select auth.uid()));

-- Crea la notificación para cada usuario, menos para quien hizo la acción.
create or replace function public.notificar(
  p_usuarios uuid[],
  p_tipo text,
  p_titulo text,
  p_cuerpo text,
  p_taller_id uuid default null,
  p_pedido_id uuid default null,
  p_cita_id uuid default null,
  p_conversacion_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.notificaciones
    (usuario_id, tipo, titulo, cuerpo, taller_id, pedido_id, cita_id, conversacion_id)
  select distinct u, p_tipo, p_titulo, coalesce(p_cuerpo, ''), p_taller_id, p_pedido_id,
         p_cita_id, p_conversacion_id
  from unnest(coalesce(p_usuarios, '{}')) as u
  where u is not null and u is distinct from auth.uid();
end;
$$;

-- Personal del taller (admin, recepción y sastres)
create or replace function public.usuarios_del_taller(p_taller_id uuid)
returns uuid[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(array_agg(user_id), '{}') from public.taller_members where taller_id = p_taller_id;
$$;

-- Cuenta del cliente (null si el taller lo registró sin cuenta)
create or replace function public.usuario_del_cliente(p_cliente_id uuid)
returns uuid[]
language sql
stable
security definer
set search_path = ''
as $$
  select case when perfil_id is null then '{}'::uuid[] else array[perfil_id] end
  from public.clientes where id = p_cliente_id;
$$;

-- Lo que se mandó a hacer, en pocas palabras
create or replace function public.encargo_de(p_pedido public.pedidos)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select nombre from public.catalogo_prendas where id = p_pedido.prenda_id),
    nullif(left(split_part(trim(coalesce(p_pedido.observaciones, '')), E'\n', 1), 60), ''),
    'tu pedido');
$$;

revoke execute on function public.notificar(uuid[], text, text, text, uuid, uuid, uuid, uuid) from anon, public;
revoke execute on function public.usuarios_del_taller(uuid) from anon, public;
revoke execute on function public.usuario_del_cliente(uuid) from anon, public;
revoke execute on function public.encargo_de(public.pedidos) from anon, public;


-- ---------------------------------------------------------------------
-- Avisos de pedidos
-- ---------------------------------------------------------------------
create or replace function public.notificar_pedido()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_taller text;
  v_cliente text;
  v_encargo text := public.encargo_de(new);
begin
  select name into v_taller from public.talleres where id = new.taller_id;
  select nombre_completo into v_cliente from public.clientes where id = new.cliente_id;

  if tg_op = 'INSERT' then
    if public.es_miembro(new.taller_id) then
      perform public.notificar(public.usuario_del_cliente(new.cliente_id), 'pedido',
        'Nuevo pedido en ' || coalesce(v_taller, 'tu taller'),
        initcap(left(v_encargo, 1)) || substr(v_encargo, 2), new.taller_id, new.id);
    else
      perform public.notificar(public.usuarios_del_taller(new.taller_id), 'solicitud',
        'Nueva solicitud de ' || coalesce(v_cliente, 'un cliente'),
        initcap(left(v_encargo, 1)) || substr(v_encargo, 2), new.taller_id, new.id);
    end if;
    return new;
  end if;

  if new.estado is distinct from old.estado then
    perform public.notificar(public.usuario_del_cliente(new.cliente_id), 'estado',
      case new.estado
        when 'En proceso' then 'Tu pedido está en confección'
        when 'Terminado' then '¡Tu pedido está listo!'
        when 'Entregado' then 'Pedido entregado'
        else 'Tu pedido cambió de estado'
      end,
      initcap(left(v_encargo, 1)) || substr(v_encargo, 2) || ' · ' || coalesce(v_taller, ''),
      new.taller_id, new.id);
  elsif new.fecha_entrega is distinct from old.fecha_entrega and new.fecha_entrega is not null then
    perform public.notificar(public.usuario_del_cliente(new.cliente_id), 'entrega',
      'Nueva fecha de entrega',
      initcap(left(v_encargo, 1)) || substr(v_encargo, 2) || ': ' || to_char(new.fecha_entrega, 'DD/MM/YYYY'),
      new.taller_id, new.id);
  end if;
  return new;
end;
$$;

drop trigger if exists notificar_pedido on public.pedidos;
create trigger notificar_pedido
  after insert or update of estado, fecha_entrega on public.pedidos
  for each row execute function public.notificar_pedido();


-- ---------------------------------------------------------------------
-- Avisos de mensajes (una sola notificación por conversación sin leer)
-- ---------------------------------------------------------------------
create or replace function public.notificar_mensaje()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_destinos uuid[];
  v_remitente text;
  v_cliente uuid;
  v_texto text;
  v_usuario uuid;
begin
  if new.eliminado then
    return new;
  end if;
  select cliente_id into v_cliente from public.conversaciones where id = new.conversacion_id;

  if new.de_taller then
    v_destinos := public.usuario_del_cliente(v_cliente);
    select name into v_remitente from public.talleres where id = new.taller_id;
  else
    v_destinos := public.usuarios_del_taller(new.taller_id);
    select nombre_completo into v_remitente from public.clientes where id = v_cliente;
  end if;
  v_texto := case when new.imagen_url is not null then '📷 Foto' else left(new.contenido, 140) end;

  foreach v_usuario in array coalesce(v_destinos, '{}') loop
    continue when v_usuario is null or v_usuario = auth.uid();
    update public.notificaciones
    set cuerpo = v_texto, created_at = now()
    where usuario_id = v_usuario and conversacion_id = new.conversacion_id
      and tipo = 'mensaje' and not leida;
    if not found then
      insert into public.notificaciones (usuario_id, tipo, titulo, cuerpo, taller_id, conversacion_id)
      values (v_usuario, 'mensaje', 'Mensaje de ' || coalesce(v_remitente, 'tu chat'), v_texto,
              new.taller_id, new.conversacion_id);
    end if;
  end loop;
  return new;
end;
$$;

drop trigger if exists notificar_mensaje on public.mensajes;
create trigger notificar_mensaje
  after insert on public.mensajes
  for each row execute function public.notificar_mensaje();


-- ---------------------------------------------------------------------
-- Avisos de reseñas
-- ---------------------------------------------------------------------
create or replace function public.notificar_resena()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.autor = 'cliente' then
    perform public.notificar(public.usuarios_del_taller(new.taller_id), 'resena',
      new.autor_nombre || ' calificó tu taller',
      repeat('★', new.calificacion) || repeat('☆', 5 - new.calificacion)
        || coalesce(' · ' || left(new.comentario, 100), ''),
      new.taller_id, new.pedido_id);
  else
    perform public.notificar(public.usuario_del_cliente(new.cliente_id), 'resena',
      new.autor_nombre || ' te calificó',
      'Califica tu pedido para ver lo que opinó de ti.',
      new.taller_id, new.pedido_id);
  end if;
  return new;
end;
$$;

do $$
begin
  if to_regclass('public.resenas') is not null then
    drop trigger if exists notificar_resena on public.resenas;
    create trigger notificar_resena
      after insert on public.resenas
      for each row execute function public.notificar_resena();
  end if;
end $$;


-- ---------------------------------------------------------------------
-- Avisos de citas
-- ---------------------------------------------------------------------
create or replace function public.notificar_cita()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_taller text;
  v_cliente text;
  v_cuando text := to_char(new.inicio at time zone 'America/Bogota', 'DD/MM "a las" HH12:MI AM');
  v_que text := case new.tipo
    when 'medidas' then 'Toma de medidas'
    when 'prueba' then 'Prueba de prenda'
    when 'entrega' then 'Entrega'
    else 'Cita' end;
begin
  select name into v_taller from public.talleres where id = new.taller_id;
  select nombre_completo into v_cliente from public.clientes where id = new.cliente_id;

  if tg_op = 'INSERT' then
    if new.creada_por = 'cliente' then
      perform public.notificar(public.usuarios_del_taller(new.taller_id), 'cita',
        'Solicitud de cita de ' || coalesce(v_cliente, 'un cliente'), v_que || ' · ' || v_cuando,
        new.taller_id, new.pedido_id, new.id);
    else
      perform public.notificar(public.usuario_del_cliente(new.cliente_id), 'cita',
        'Tienes una cita en ' || coalesce(v_taller, 'tu taller'), v_que || ' · ' || v_cuando,
        new.taller_id, new.pedido_id, new.id);
    end if;
    return new;
  end if;

  if new.estado is distinct from old.estado then
    if new.estado = 'confirmada' then
      perform public.notificar(public.usuario_del_cliente(new.cliente_id), 'cita',
        '¡Cita confirmada!', v_que || ' en ' || coalesce(v_taller, 'tu taller') || ' · ' || v_cuando,
        new.taller_id, new.pedido_id, new.id);
    elsif new.estado = 'cancelada' then
      perform public.notificar(
        public.usuario_del_cliente(new.cliente_id) || public.usuarios_del_taller(new.taller_id), 'cita',
        'Cita cancelada', v_que || ' · ' || v_cuando, new.taller_id, new.pedido_id, new.id);
    end if;
  elsif new.inicio is distinct from old.inicio then
    perform public.notificar(public.usuario_del_cliente(new.cliente_id), 'cita',
      'Tu cita cambió de hora', v_que || ' en ' || coalesce(v_taller, 'tu taller') || ' · ' || v_cuando,
      new.taller_id, new.pedido_id, new.id);
  end if;
  return new;
end;
$$;

drop trigger if exists notificar_cita on public.citas;
create trigger notificar_cita
  after insert or update of estado, inicio on public.citas
  for each row execute function public.notificar_cita();

revoke execute on function public.notificar_pedido() from anon, public;
revoke execute on function public.notificar_mensaje() from anon, public;
revoke execute on function public.notificar_resena() from anon, public;
revoke execute on function public.notificar_cita() from anon, public;


-- ---------------------------------------------------------------------
-- Realtime
-- ---------------------------------------------------------------------
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'supabase_realtime' and tablename = 'notificaciones') then
      alter publication supabase_realtime add table public.notificaciones;
    end if;
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'supabase_realtime' and tablename = 'citas') then
      alter publication supabase_realtime add table public.citas;
    end if;
  end if;
end $$;

commit;
