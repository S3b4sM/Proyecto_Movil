-- =====================================================================
-- Aplica en un solo paso las migraciones 2, 3 y 4
-- =====================================================================
-- Para bases de datos que solo tienen 20261026120000_esquema_inicial.sql.
-- Supabase Dashboard -> SQL Editor -> pegar TODO este archivo -> Run
--
-- Es seguro ejecutarlo más de una vez: cada parte comprueba lo que ya
-- existe. Contenido copiado, en orden, de:
--   migrations/20261027090000_chat.sql
--   migrations/20261028090000_perfil_y_catalogo.sql
--   migrations/20261029090000_fichas_medidas.sql
-- (Si cambias una migración, vuelve a generar este archivo.)
-- =====================================================================


-- >>>>>>>>>> 20261027090000_chat.sql
-- =====================================================================
-- Chat entre el personal del taller y sus clientes
-- =====================================================================
-- Ejecutar una vez, después de 20261026120000_esquema_inicial.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- Se puede ejecutar más de una vez sin errores.
--
-- Una conversación por (taller, cliente). Cualquier miembro del taller
-- habla en nombre del taller; el cliente participa si tiene cuenta
-- enlazada (clientes.perfil_id).
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Tablas
-- ---------------------------------------------------------------------
create table if not exists public.conversaciones (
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

create index if not exists conversaciones_taller_reciente_idx
  on public.conversaciones (taller_id, ultimo_mensaje_at desc nulls last);

create table if not exists public.mensajes (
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

create index if not exists mensajes_conversacion_idx
  on public.mensajes (conversacion_id, created_at);


-- ---------------------------------------------------------------------
-- Autorización
-- ---------------------------------------------------------------------
-- ¿La conversación es del cliente enlazado al usuario actual?
create or replace function public.es_mi_conversacion(p_conversacion_id uuid)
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
create or replace function public.mensajes_antes_de_insertar()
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

drop trigger if exists mensajes_antes_de_insertar on public.mensajes;
create trigger mensajes_antes_de_insertar
  before insert on public.mensajes
  for each row execute function public.mensajes_antes_de_insertar();

-- Actualiza el resumen de la conversación y los contadores de no leídos.
create or replace function public.mensajes_actualizar_conversacion()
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

drop trigger if exists mensajes_actualizar_conversacion on public.mensajes;
create trigger mensajes_actualizar_conversacion
  after insert on public.mensajes
  for each row execute function public.mensajes_actualizar_conversacion();


-- ---------------------------------------------------------------------
-- RPC: marcar una conversación como leída por el lado de quien llama
-- ---------------------------------------------------------------------
create or replace function public.marcar_conversacion_leida(p_conversacion_id uuid)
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
drop policy if exists "conversaciones: el personal y el cliente ven la suya" on public.conversaciones;
create policy "conversaciones: el personal y el cliente ven la suya"
  on public.conversaciones for select to authenticated
  using (public.es_miembro(taller_id) or public.es_mi_cliente(cliente_id));

drop policy if exists "conversaciones: el personal o el cliente la inician" on public.conversaciones;
create policy "conversaciones: el personal o el cliente la inician"
  on public.conversaciones for insert to authenticated
  with check (public.es_miembro(taller_id) or public.es_mi_cliente(cliente_id));

drop policy if exists "conversaciones: admin o recepción elimina" on public.conversaciones;
create policy "conversaciones: admin o recepción elimina"
  on public.conversaciones for delete to authenticated
  using (public.es_miembro(taller_id, array['admin', 'receptionist']::public.app_role[]));

drop policy if exists "mensajes: participantes ven" on public.mensajes;
create policy "mensajes: participantes ven"
  on public.mensajes for select to authenticated
  using (public.es_miembro(taller_id) or public.es_mi_conversacion(conversacion_id));

drop policy if exists "mensajes: participantes escriben" on public.mensajes;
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
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'supabase_realtime' and tablename = 'conversaciones') then
      alter publication supabase_realtime add table public.conversaciones;
    end if;
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'supabase_realtime' and tablename = 'mensajes') then
      alter publication supabase_realtime add table public.mensajes;
    end if;
  end if;
end $$;

commit;

-- >>>>>>>>>> 20261028090000_perfil_y_catalogo.sql
-- =====================================================================
-- Fotos de perfil/portada y catálogo de trabajos del sastre
-- =====================================================================
-- Ejecutar una vez, después de 20261027090000_chat.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- * profiles.portada_url: foto de portada personal (avatar_url ya existe).
-- * Bucket "perfiles": cada usuario sube solo a su carpeta "<user_id>/".
-- * catalogo_prendas.creado_por: quién subió cada trabajo. El sastre
--   agrega trabajos al catálogo de su taller y edita/elimina los suyos;
--   el admin sigue gestionando todo el catálogo.
-- * Las fotos del catálogo van en "talleres_media/<taller_id>/catalogo/".
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Perfil: portada
-- ---------------------------------------------------------------------
alter table public.profiles
  add column if not exists portada_url text;


-- ---------------------------------------------------------------------
-- Catálogo: autor de cada trabajo
-- ---------------------------------------------------------------------
alter table public.catalogo_prendas
  add column if not exists creado_por uuid
    references public.profiles (id) on delete set null
    default auth.uid();

-- ¿El usuario actual puede modificar este trabajo del catálogo?
-- Admin del taller: cualquiera. Sastre del taller: solo los suyos.
create or replace function public.puedo_editar_catalogo(
  p_taller_id uuid,
  p_creado_por uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.es_miembro(p_taller_id, array['admin']::public.app_role[])
      or (p_creado_por = auth.uid()
          and public.es_miembro(p_taller_id, array['tailor']::public.app_role[]));
$$;

revoke execute on function public.puedo_editar_catalogo(uuid, uuid) from anon, public;
grant execute on function public.puedo_editar_catalogo(uuid, uuid) to authenticated, service_role;

drop policy if exists "catalogo: el admin crea" on public.catalogo_prendas;
drop policy if exists "catalogo: el admin edita" on public.catalogo_prendas;
drop policy if exists "catalogo: el admin elimina" on public.catalogo_prendas;
drop policy if exists "catalogo: admin o sastre crean" on public.catalogo_prendas;
drop policy if exists "catalogo: admin o autor editan" on public.catalogo_prendas;
drop policy if exists "catalogo: admin o autor eliminan" on public.catalogo_prendas;

-- El admin puede crear a nombre de cualquiera; el sastre, solo a su nombre
create policy "catalogo: admin o sastre crean"
  on public.catalogo_prendas for insert to authenticated
  with check (
    public.es_miembro(taller_id, array['admin']::public.app_role[])
    or (creado_por = auth.uid()
        and public.es_miembro(taller_id, array['tailor']::public.app_role[]))
  );

create policy "catalogo: admin o autor editan"
  on public.catalogo_prendas for update to authenticated
  using (public.puedo_editar_catalogo(taller_id, creado_por))
  with check (public.puedo_editar_catalogo(taller_id, creado_por));

create policy "catalogo: admin o autor eliminan"
  on public.catalogo_prendas for delete to authenticated
  using (public.puedo_editar_catalogo(taller_id, creado_por));


-- ---------------------------------------------------------------------
-- Storage: fotos personales (avatar y portada)
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('perfiles', 'perfiles', true)
on conflict (id) do nothing;

drop policy if exists "perfiles: cada usuario sube a su carpeta" on storage.objects;
create policy "perfiles: cada usuario sube a su carpeta"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'perfiles'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "perfiles: cada usuario borra de su carpeta" on storage.objects;
create policy "perfiles: cada usuario borra de su carpeta"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'perfiles'
    and (storage.foldername(name))[1] = auth.uid()::text
  );


-- ---------------------------------------------------------------------
-- Storage: fotos del catálogo (sastres y admin del taller)
-- ---------------------------------------------------------------------
drop policy if exists "talleres_media: el personal sube al catalogo" on storage.objects;
create policy "talleres_media: el personal sube al catalogo"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'talleres_media'
    and (storage.foldername(name))[2] = 'catalogo'
    and public.es_miembro(
      ((storage.foldername(name))[1])::uuid,
      array['admin', 'tailor']::public.app_role[]
    )
  );

commit;

-- >>>>>>>>>> 20261029090000_fichas_medidas.sql
-- =====================================================================
-- Fichas de medidas compartidas entre el cliente y sus talleres
-- =====================================================================
-- Ejecutar una vez, después de 20261028090000_perfil_y_catalogo.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- Una ficha (dama o caballero) pertenece a:
--   * la CUENTA del cliente (perfil_id): la crea él en "Mis medidas" y
--     la ven y pueden editar los talleres donde está registrado; o
--   * el REGISTRO del cliente en un taller (cliente_id), cuando no usa la
--     app: la crea el personal del taller. Si luego se registra con ese
--     correo, también la ve.
-- Ninguna medida es obligatoria: datos guarda solo las que se llenaron.
-- =====================================================================

begin;

create table if not exists public.fichas_medidas (
  id               uuid primary key default gen_random_uuid(),
  perfil_id        uuid references public.profiles (id) on delete cascade,
  cliente_id       uuid references public.clientes (id) on delete cascade,
  nombre           text not null default 'Mis medidas'
                   check (length(trim(nombre)) between 1 and 60),
  genero           text not null default 'caballero'
                   check (genero in ('dama', 'caballero')),
  datos            jsonb not null default '{}'::jsonb
                   check (jsonb_typeof(datos) = 'object'),
  notas            text,
  actualizado_por  uuid references public.profiles (id) on delete set null,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  -- Exactamente un dueño: la cuenta o el registro en el taller
  check (num_nonnulls(perfil_id, cliente_id) = 1)
);

create index if not exists fichas_medidas_perfil_idx on public.fichas_medidas (perfil_id);
create index if not exists fichas_medidas_cliente_idx on public.fichas_medidas (cliente_id);


-- ---------------------------------------------------------------------
-- Quién editó por última vez (lo fija el servidor)
-- ---------------------------------------------------------------------
create or replace function public.fichas_medidas_auditar()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.actualizado_por := coalesce(auth.uid(), new.actualizado_por);
  new.updated_at := now();
  if tg_op = 'UPDATE' then
    -- El dueño de la ficha no cambia al editarla
    new.perfil_id := old.perfil_id;
    new.cliente_id := old.cliente_id;
    new.created_at := old.created_at;
  end if;
  return new;
end;
$$;

drop trigger if exists fichas_medidas_auditar on public.fichas_medidas;
create trigger fichas_medidas_auditar
  before insert or update on public.fichas_medidas
  for each row execute function public.fichas_medidas_auditar();


-- ---------------------------------------------------------------------
-- Autorización
-- ---------------------------------------------------------------------
-- Ver y editar: el dueño de la cuenta, el cliente enlazado al registro,
-- o el personal de un taller donde ese cliente está registrado.
create or replace function public.puedo_gestionar_ficha(
  p_perfil_id uuid,
  p_cliente_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    (p_perfil_id is not null and p_perfil_id = auth.uid())
    or (p_cliente_id is not null and (
          public.es_mi_cliente(p_cliente_id)
          or exists (
            select 1 from public.clientes c
            where c.id = p_cliente_id and public.es_miembro(c.taller_id)
          )))
    or (p_perfil_id is not null and exists (
          select 1 from public.clientes c
          where c.perfil_id = p_perfil_id and public.es_miembro(c.taller_id)
        ));
$$;

-- Eliminar: el dueño de la cuenta borra sus fichas; las de un registro
-- las borra el personal de ese taller. El taller no borra fichas que
-- son de la cuenta del cliente.
create or replace function public.puedo_eliminar_ficha(
  p_perfil_id uuid,
  p_cliente_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    (p_perfil_id is not null and p_perfil_id = auth.uid())
    or (p_cliente_id is not null and exists (
          select 1 from public.clientes c
          where c.id = p_cliente_id and public.es_miembro(c.taller_id)
        ));
$$;

revoke execute on function public.puedo_gestionar_ficha(uuid, uuid) from anon, public;
revoke execute on function public.puedo_eliminar_ficha(uuid, uuid) from anon, public;
revoke execute on function public.fichas_medidas_auditar() from anon, public;
grant execute on function public.puedo_gestionar_ficha(uuid, uuid) to authenticated, service_role;
grant execute on function public.puedo_eliminar_ficha(uuid, uuid) to authenticated, service_role;

alter table public.fichas_medidas enable row level security;

drop policy if exists "fichas: ver" on public.fichas_medidas;
drop policy if exists "fichas: crear" on public.fichas_medidas;
drop policy if exists "fichas: editar" on public.fichas_medidas;
drop policy if exists "fichas: eliminar" on public.fichas_medidas;

create policy "fichas: ver"
  on public.fichas_medidas for select to authenticated
  using (public.puedo_gestionar_ficha(perfil_id, cliente_id));

create policy "fichas: crear"
  on public.fichas_medidas for insert to authenticated
  with check (public.puedo_gestionar_ficha(perfil_id, cliente_id));

create policy "fichas: editar"
  on public.fichas_medidas for update to authenticated
  using (public.puedo_gestionar_ficha(perfil_id, cliente_id))
  with check (public.puedo_gestionar_ficha(perfil_id, cliente_id));

create policy "fichas: eliminar"
  on public.fichas_medidas for delete to authenticated
  using (public.puedo_eliminar_ficha(perfil_id, cliente_id));

revoke all on public.fichas_medidas from anon;


-- ---------------------------------------------------------------------
-- Copiar las medidas que ya hubiera en medidas_clientes (una ficha del
-- taller por cliente). Solo la primera vez.
-- ---------------------------------------------------------------------
insert into public.fichas_medidas (cliente_id, nombre, genero, datos, created_at, updated_at)
select
  m.cliente_id,
  'Medidas del taller',
  case when m.datos_medidas ? 'busto' then 'dama' else 'caballero' end,
  m.datos_medidas - 'nombre_ficha' - 'genero' - 'notas',
  m.created_at,
  m.updated_at
from public.medidas_clientes m
-- Se omiten fichas de clientes que ya no existen
where exists (select 1 from public.clientes c where c.id = m.cliente_id)
and not exists (
  select 1 from public.fichas_medidas f
  where f.cliente_id = m.cliente_id and f.nombre = 'Medidas del taller'
);

commit;
