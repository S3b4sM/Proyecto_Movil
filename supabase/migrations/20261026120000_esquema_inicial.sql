-- =====================================================================
-- Modistapp - Esquema inicial (proyecto Supabase xjnmqopvditzsyrihcyn)
-- =====================================================================
-- Ejecutar UNA vez en una base de datos vacía:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- Convención de nombres:
--   * profiles, talleres, taller_members -> columnas en inglés
--     (coinciden con los metadatos de Supabase Auth: full_name, phone, city)
--   * clientes, catalogo_prendas, medidas_clientes, pedidos, pagos,
--     egresos, materiales -> columnas en español
--
-- Multitenant: todas las tablas operativas tienen taller_id y las
-- políticas RLS solo dejan ver/editar los datos de los talleres a los
-- que pertenece el usuario (taller_members).
--
-- Roles dentro de un taller (taller_members.role):
--   admin         -> dueño: todo, incluido personal y finanzas
--   receptionist  -> clientes, pedidos, pagos, egresos, inventario
--   tailor        -> clientes, medidas, pedidos (sin finanzas)
-- Un usuario sin fila en taller_members es un cliente.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Tipos
-- ---------------------------------------------------------------------
create type public.app_role as enum ('admin', 'receptionist', 'tailor');

create type public.estado_pedido as enum (
  'Pendiente', 'En proceso', 'Terminado', 'Entregado'
);

create type public.tipo_pago as enum ('abono', 'pago_final');

create type public.metodo_pago as enum (
  'efectivo', 'transferencia', 'tarjeta', 'otro'
);


-- ---------------------------------------------------------------------
-- Utilidades
-- ---------------------------------------------------------------------
create function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;


-- ---------------------------------------------------------------------
-- profiles: un perfil por cuenta de Supabase Auth (lo crea un trigger)
-- ---------------------------------------------------------------------
create table public.profiles (
  id          uuid primary key references auth.users (id) on delete cascade,
  full_name   text not null default '',
  email       text,
  phone       text,
  city        text,
  avatar_url  text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create trigger profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();


-- ---------------------------------------------------------------------
-- talleres: cada sastrería (tenant)
-- ---------------------------------------------------------------------
create table public.talleres (
  id                uuid primary key default gen_random_uuid(),
  owner_id          uuid not null references public.profiles (id) on delete restrict,
  name              text not null check (length(trim(name)) > 0),
  specialty         text,
  description       text,
  address           text,
  phone             text,
  years_experience  integer not null default 0 check (years_experience >= 0),
  latitude          double precision check (latitude between -90 and 90),
  longitude         double precision check (longitude between -180 and 180),
  banner_url        text,
  galeria           text[] not null default '{}',
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

create index talleres_owner_id_idx on public.talleres (owner_id);

create trigger talleres_updated_at
  before update on public.talleres
  for each row execute function public.set_updated_at();


-- ---------------------------------------------------------------------
-- taller_members: personal de cada taller y su rol
-- ---------------------------------------------------------------------
create table public.taller_members (
  id          uuid primary key default gen_random_uuid(),
  taller_id   uuid not null references public.talleres (id) on delete cascade,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  role        public.app_role not null,
  created_at  timestamptz not null default now(),
  unique (taller_id, user_id)
);

create index taller_members_user_id_idx on public.taller_members (user_id);


-- ---------------------------------------------------------------------
-- clientes: clientes de cada taller.
-- perfil_id se enlaza solo si el cliente tiene cuenta en la app con el
-- mismo correo (y confirmado); así puede ver sus pedidos y medidas.
-- ---------------------------------------------------------------------
create table public.clientes (
  id               uuid primary key default gen_random_uuid(),
  taller_id        uuid not null references public.talleres (id) on delete cascade,
  perfil_id        uuid references public.profiles (id) on delete set null,
  nombre_completo  text not null check (length(trim(nombre_completo)) > 0),
  email            text,
  telefono         text,
  notas            text,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  unique (id, taller_id)  -- permite FKs compuestas que impiden mezclar talleres
);

create unique index clientes_taller_email_key
  on public.clientes (taller_id, lower(email)) where email is not null;
create index clientes_perfil_id_idx on public.clientes (perfil_id);

create trigger clientes_updated_at
  before update on public.clientes
  for each row execute function public.set_updated_at();


-- ---------------------------------------------------------------------
-- catalogo_prendas: prendas/servicios que ofrece cada taller
-- ---------------------------------------------------------------------
create table public.catalogo_prendas (
  id           uuid primary key default gen_random_uuid(),
  taller_id    uuid not null references public.talleres (id) on delete cascade,
  nombre       text not null check (length(trim(nombre)) > 0),
  tipo         text,
  descripcion  text,
  precio_base  numeric(12, 2) not null default 0 check (precio_base >= 0),
  imagen_url   text,
  activo       boolean not null default true,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (id, taller_id)
);

create index catalogo_prendas_taller_id_idx on public.catalogo_prendas (taller_id);

create trigger catalogo_prendas_updated_at
  before update on public.catalogo_prendas
  for each row execute function public.set_updated_at();


-- ---------------------------------------------------------------------
-- medidas_clientes: ficha de medidas (JSONB), una por cliente
-- ---------------------------------------------------------------------
create table public.medidas_clientes (
  id             uuid primary key default gen_random_uuid(),
  taller_id      uuid not null,
  cliente_id     uuid not null,
  datos_medidas  jsonb not null default '{}'::jsonb
                 check (jsonb_typeof(datos_medidas) = 'object'),
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (cliente_id, taller_id),
  foreign key (cliente_id, taller_id)
    references public.clientes (id, taller_id) on delete cascade
);

create trigger medidas_clientes_updated_at
  before update on public.medidas_clientes
  for each row execute function public.set_updated_at();


-- ---------------------------------------------------------------------
-- pedidos: órdenes de confección
-- ---------------------------------------------------------------------
create table public.pedidos (
  id             uuid primary key default gen_random_uuid(),
  taller_id      uuid not null references public.talleres (id) on delete cascade,
  cliente_id     uuid not null,
  prenda_id      uuid,
  estado         public.estado_pedido not null default 'Pendiente',
  precio_total   numeric(12, 2) not null default 0 check (precio_total >= 0),
  fecha_entrega  date,
  observaciones  text,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (id, taller_id),
  foreign key (cliente_id, taller_id)
    references public.clientes (id, taller_id) on delete restrict,
  foreign key (prenda_id, taller_id)
    references public.catalogo_prendas (id, taller_id) on delete restrict
);

create index pedidos_taller_id_created_at_idx on public.pedidos (taller_id, created_at desc);
create index pedidos_cliente_id_idx on public.pedidos (cliente_id);

create trigger pedidos_updated_at
  before update on public.pedidos
  for each row execute function public.set_updated_at();


-- ---------------------------------------------------------------------
-- pagos: abonos y pagos finales de un pedido
-- ---------------------------------------------------------------------
create table public.pagos (
  id              uuid primary key default gen_random_uuid(),
  taller_id       uuid not null,
  pedido_id       uuid not null,
  monto           numeric(12, 2) not null check (monto > 0),
  tipo            public.tipo_pago not null default 'abono',
  metodo          public.metodo_pago not null default 'efectivo',
  registrado_por  uuid references public.profiles (id) on delete set null default auth.uid(),
  created_at      timestamptz not null default now(),
  foreign key (pedido_id, taller_id)
    references public.pedidos (id, taller_id) on delete cascade
);

create index pagos_pedido_id_idx on public.pagos (pedido_id);
create index pagos_taller_id_created_at_idx on public.pagos (taller_id, created_at desc);


-- ---------------------------------------------------------------------
-- egresos: gastos del taller
-- ---------------------------------------------------------------------
create table public.egresos (
  id              uuid primary key default gen_random_uuid(),
  taller_id       uuid not null references public.talleres (id) on delete cascade,
  monto           numeric(12, 2) not null check (monto > 0),
  categoria       text not null default 'general',
  descripcion     text,
  fecha           date not null default current_date,
  registrado_por  uuid references public.profiles (id) on delete set null default auth.uid(),
  created_at      timestamptz not null default now()
);

create index egresos_taller_id_fecha_idx on public.egresos (taller_id, fecha desc);


-- ---------------------------------------------------------------------
-- materiales: inventario del taller (alerta cuando cantidad <= stock_minimo)
-- ---------------------------------------------------------------------
create table public.materiales (
  id              uuid primary key default gen_random_uuid(),
  taller_id       uuid not null references public.talleres (id) on delete cascade,
  nombre          text not null check (length(trim(nombre)) > 0),
  unidad          text not null default 'unidad',  -- metro, unidad, rollo...
  cantidad        numeric(12, 2) not null default 0 check (cantidad >= 0),
  stock_minimo    numeric(12, 2) not null default 0 check (stock_minimo >= 0),
  costo_unitario  numeric(12, 2) check (costo_unitario >= 0),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create index materiales_taller_id_idx on public.materiales (taller_id);

create trigger materiales_updated_at
  before update on public.materiales
  for each row execute function public.set_updated_at();


-- ---------------------------------------------------------------------
-- Vista: pedidos con lo pagado y el saldo pendiente.
-- security_invoker -> aplica las políticas RLS de quien consulta.
-- ---------------------------------------------------------------------
create view public.pedidos_con_saldo
with (security_invoker = true) as
select
  p.*,
  coalesce(sum(pg.monto), 0)::numeric(12, 2)                  as total_pagado,
  (p.precio_total - coalesce(sum(pg.monto), 0))::numeric(12, 2) as saldo
from public.pedidos p
left join public.pagos pg on pg.pedido_id = p.id
group by p.id;


-- =====================================================================
-- Funciones de autorización (security definer para que las políticas
-- RLS puedan consultar taller_members sin recursión)
-- =====================================================================

-- ¿El usuario actual pertenece al taller (opcionalmente con alguno de
-- los roles indicados)?
create function public.es_miembro(
  p_taller_id uuid,
  p_roles public.app_role[] default null
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.taller_members m
    where m.taller_id = p_taller_id
      and m.user_id = auth.uid()
      and (p_roles is null or m.role = any (p_roles))
  );
$$;

-- ¿El cliente pertenece a la cuenta del usuario actual?
create function public.es_mi_cliente(p_cliente_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.clientes c
    where c.id = p_cliente_id and c.perfil_id = auth.uid()
  );
$$;

-- ¿El usuario actual comparte algún taller con p_user_id?
create function public.comparte_taller(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.taller_members yo
    join public.taller_members otro on otro.taller_id = yo.taller_id
    where yo.user_id = auth.uid() and otro.user_id = p_user_id
  );
$$;


-- =====================================================================
-- Registro de usuarios (trigger sobre auth.users)
-- =====================================================================
-- Al registrarse con supabase.auth.signUp(data: {...}):
--   * siempre crea la fila en profiles con full_name / phone / city
--   * si data trae 'taller_name', crea el taller y al usuario como admin
--     (registro de dueño de sastrería, en una sola transacción)
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_taller_id uuid;
begin
  insert into public.profiles (id, full_name, email, phone, city)
  values (
    new.id,
    coalesce(nullif(trim(meta ->> 'full_name'), ''), split_part(new.email, '@', 1)),
    new.email,
    nullif(trim(meta ->> 'phone'), ''),
    nullif(trim(meta ->> 'city'), '')
  );

  if nullif(trim(meta ->> 'taller_name'), '') is not null then
    insert into public.talleres (owner_id, name, specialty, address, phone, years_experience)
    values (
      new.id,
      trim(meta ->> 'taller_name'),
      nullif(trim(meta ->> 'specialty'), ''),
      nullif(trim(meta ->> 'address'), ''),
      nullif(trim(meta ->> 'phone'), ''),
      greatest(coalesce((meta ->> 'years_experience')::integer, 0), 0)
    )
    returning id into v_taller_id;

    insert into public.taller_members (taller_id, user_id, role)
    values (v_taller_id, new.id, 'admin');
  end if;

  -- Si el correo ya viene confirmado, enlazar clientes existentes
  if new.email_confirmed_at is not null then
    update public.clientes
    set perfil_id = new.id
    where perfil_id is null and lower(email) = lower(new.email);
  end if;

  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();


-- Cuando un usuario confirma (o cambia) su correo, enlaza los clientes
-- registrados por talleres con su cuenta. Solo con correo confirmado (evita que alguien se registre
-- con un correo ajeno para ver pedidos de otro).
create function public.enlazar_clientes_por_email()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.email_confirmed_at is not null and new.email is not null then
    update public.clientes
    set perfil_id = new.id
    where perfil_id is null and lower(email) = lower(new.email);

    update public.profiles set email = new.email where id = new.id;
  end if;
  return new;
end;
$$;

create trigger on_auth_user_confirmed
  after update of email_confirmed_at, email on auth.users
  for each row execute function public.enlazar_clientes_por_email();


-- Al crear/editar un cliente con correo, lo enlaza a una cuenta existente
-- con ese correo confirmado.
create function public.clientes_enlazar_perfil()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.email is not null and new.perfil_id is null then
    select u.id into new.perfil_id
    from auth.users u
    where lower(u.email) = lower(new.email) and u.email_confirmed_at is not null
    limit 1;
  end if;
  return new;
end;
$$;

create trigger clientes_enlazar_perfil
  before insert or update of email on public.clientes
  for each row execute function public.clientes_enlazar_perfil();


-- =====================================================================
-- RPC
-- =====================================================================

-- Añade una foto a la galería del taller (solo admin; lo valida RLS).
create function public.add_galeria_foto(p_taller_id uuid, p_url text)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  update public.talleres
  set galeria = array_append(galeria, p_url)
  where id = p_taller_id;

  if not found then
    raise exception 'No tienes permiso para modificar este taller'
      using errcode = '42501';
  end if;
end;
$$;


-- =====================================================================
-- Row Level Security
-- =====================================================================
alter table public.profiles          enable row level security;
alter table public.talleres          enable row level security;
alter table public.taller_members    enable row level security;
alter table public.clientes          enable row level security;
alter table public.catalogo_prendas  enable row level security;
alter table public.medidas_clientes  enable row level security;
alter table public.pedidos           enable row level security;
alter table public.pagos             enable row level security;
alter table public.egresos           enable row level security;
alter table public.materiales        enable row level security;

-- profiles ------------------------------------------------------------
create policy "profiles: ver el propio y el del personal del taller"
  on public.profiles for select to authenticated
  using (id = auth.uid() or public.comparte_taller(id));

create policy "profiles: editar el propio"
  on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- talleres (directorio público para usuarios con sesión) ---------------
create policy "talleres: todos pueden ver"
  on public.talleres for select to authenticated
  using (true);

create policy "talleres: el admin edita"
  on public.talleres for update to authenticated
  using (public.es_miembro(id, array['admin']::public.app_role[]))
  with check (public.es_miembro(id, array['admin']::public.app_role[]));

-- taller_members ------------------------------------------------------
create policy "taller_members: ver la propia membresía y el equipo"
  on public.taller_members for select to authenticated
  using (user_id = auth.uid() or public.es_miembro(taller_id));

create policy "taller_members: el admin agrega personal"
  on public.taller_members for insert to authenticated
  with check (public.es_miembro(taller_id, array['admin']::public.app_role[]));

create policy "taller_members: el admin cambia roles"
  on public.taller_members for update to authenticated
  using (public.es_miembro(taller_id, array['admin']::public.app_role[]))
  with check (public.es_miembro(taller_id, array['admin']::public.app_role[]));

create policy "taller_members: el admin quita personal (no a sí mismo)"
  on public.taller_members for delete to authenticated
  using (public.es_miembro(taller_id, array['admin']::public.app_role[])
         and user_id <> auth.uid());

-- clientes ------------------------------------------------------------
create policy "clientes: el personal ve; el cliente se ve a sí mismo"
  on public.clientes for select to authenticated
  using (public.es_miembro(taller_id) or perfil_id = auth.uid());

create policy "clientes: el personal crea"
  on public.clientes for insert to authenticated
  with check (public.es_miembro(taller_id));

create policy "clientes: el personal edita"
  on public.clientes for update to authenticated
  using (public.es_miembro(taller_id)) with check (public.es_miembro(taller_id));

create policy "clientes: admin o recepción elimina"
  on public.clientes for delete to authenticated
  using (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]));

-- catalogo_prendas (visible para todos; lo gestiona el admin) ---------
create policy "catalogo: todos pueden ver"
  on public.catalogo_prendas for select to authenticated
  using (true);

create policy "catalogo: el admin crea"
  on public.catalogo_prendas for insert to authenticated
  with check (public.es_miembro(taller_id, array['admin']::public.app_role[]));

create policy "catalogo: el admin edita"
  on public.catalogo_prendas for update to authenticated
  using (public.es_miembro(taller_id, array['admin']::public.app_role[]))
  with check (public.es_miembro(taller_id, array['admin']::public.app_role[]));

create policy "catalogo: el admin elimina"
  on public.catalogo_prendas for delete to authenticated
  using (public.es_miembro(taller_id, array['admin']::public.app_role[]));

-- medidas_clientes ----------------------------------------------------
create policy "medidas: el personal ve; el cliente ve las suyas"
  on public.medidas_clientes for select to authenticated
  using (public.es_miembro(taller_id) or public.es_mi_cliente(cliente_id));

create policy "medidas: el personal crea"
  on public.medidas_clientes for insert to authenticated
  with check (public.es_miembro(taller_id));

create policy "medidas: el personal edita"
  on public.medidas_clientes for update to authenticated
  using (public.es_miembro(taller_id)) with check (public.es_miembro(taller_id));

create policy "medidas: el personal elimina"
  on public.medidas_clientes for delete to authenticated
  using (public.es_miembro(taller_id));

-- pedidos -------------------------------------------------------------
create policy "pedidos: el personal ve; el cliente ve los suyos"
  on public.pedidos for select to authenticated
  using (public.es_miembro(taller_id) or public.es_mi_cliente(cliente_id));

create policy "pedidos: el personal crea"
  on public.pedidos for insert to authenticated
  with check (public.es_miembro(taller_id));

create policy "pedidos: el personal edita"
  on public.pedidos for update to authenticated
  using (public.es_miembro(taller_id)) with check (public.es_miembro(taller_id));

create policy "pedidos: admin o recepción elimina"
  on public.pedidos for delete to authenticated
  using (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]));

-- pagos (finanzas: admin y recepción) ---------------------------------
create policy "pagos: finanzas ve; el cliente ve los suyos"
  on public.pagos for select to authenticated
  using (
    public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[])
    or exists (
      select 1 from public.pedidos p
      where p.id = pedido_id and public.es_mi_cliente(p.cliente_id)
    )
  );

create policy "pagos: finanzas registra"
  on public.pagos for insert to authenticated
  with check (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]));

create policy "pagos: el admin corrige"
  on public.pagos for update to authenticated
  using (public.es_miembro(taller_id, array['admin']::public.app_role[]))
  with check (public.es_miembro(taller_id, array['admin']::public.app_role[]));

create policy "pagos: el admin elimina"
  on public.pagos for delete to authenticated
  using (public.es_miembro(taller_id, array['admin']::public.app_role[]));

-- egresos (finanzas: admin y recepción) -------------------------------
create policy "egresos: finanzas gestiona"
  on public.egresos for all to authenticated
  using (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]))
  with check (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]));

-- materiales (todo el personal ve; admin y recepción gestionan) -------
create policy "materiales: el personal ve"
  on public.materiales for select to authenticated
  using (public.es_miembro(taller_id));

create policy "materiales: admin o recepción crea"
  on public.materiales for insert to authenticated
  with check (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]));

create policy "materiales: admin o recepción edita"
  on public.materiales for update to authenticated
  using (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]))
  with check (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]));

create policy "materiales: admin o recepción elimina"
  on public.materiales for delete to authenticated
  using (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]));


-- Sin sesión (rol anon) no se accede a ninguna tabla.
revoke all on all tables in schema public from anon;
revoke execute on all functions in schema public from anon, public;
grant execute on function public.es_miembro(uuid, public.app_role[]) to authenticated;
grant execute on function public.es_mi_cliente(uuid) to authenticated;
grant execute on function public.comparte_taller(uuid) to authenticated;
grant execute on function public.add_galeria_foto(uuid, text) to authenticated;
grant execute on all functions in schema public to service_role;


-- =====================================================================
-- Storage: fotos de los talleres en "talleres_media/<taller_id>/..."
-- =====================================================================
insert into storage.buckets (id, name, public)
values ('talleres_media', 'talleres_media', true)
on conflict (id) do nothing;

create policy "talleres_media: el admin sube a la carpeta de su taller"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'talleres_media'
    and public.es_miembro(
      ((storage.foldername(name))[1])::uuid,
      array['admin']::public.app_role[]
    )
  );

create policy "talleres_media: el admin borra de la carpeta de su taller"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'talleres_media'
    and public.es_miembro(
      ((storage.foldername(name))[1])::uuid,
      array['admin']::public.app_role[]
    )
  );

commit;
