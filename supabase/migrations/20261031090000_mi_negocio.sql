-- =====================================================================
-- "Mi Negocio": logo, horario, servicios y edición por todo el equipo
-- =====================================================================
-- Ejecutar una vez, después de 20261030090000_pedidos_realtime.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- * talleres.logo_url y talleres.horario (jsonb por día de la semana).
-- * Cualquier miembro del taller (admin, sastre o recepción) puede editar
--   los datos del taller, la portada, el logo, el horario, la galería,
--   los servicios y el catálogo. El dueño (owner_id) no se puede cambiar.
-- * Tabla nueva servicios_taller: lo que ofrece el taller.
-- * Fotos en "talleres_media/<taller_id>/...": el equipo sube y borra.
-- * Realtime en talleres, servicios_taller y catalogo_prendas.
-- Solo agrega cosas o amplía permisos; no borra datos. Se puede ejecutar
-- más de una vez.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Talleres: logo y horario de atención
-- ---------------------------------------------------------------------
-- horario: {"lun": {"abre": "08:00", "cierra": "18:00"}, "dom": null, ...}
-- Un día ausente o null = cerrado.
alter table public.talleres
  add column if not exists logo_url text,
  add column if not exists horario jsonb not null default '{}'::jsonb;

-- El equipo completo edita los datos del taller
drop policy if exists "talleres: el admin edita" on public.talleres;
drop policy if exists "talleres: el personal edita" on public.talleres;
create policy "talleres: el personal edita"
  on public.talleres for update to authenticated
  using (public.es_miembro(id))
  with check (public.es_miembro(id));

-- El dueño del taller no cambia al editar
create or replace function public.talleres_conservar_dueno()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.owner_id := old.owner_id;
  return new;
end;
$$;

drop trigger if exists talleres_conservar_dueno on public.talleres;
create trigger talleres_conservar_dueno
  before update on public.talleres
  for each row execute function public.talleres_conservar_dueno();

-- Quitar una foto de la galería (la contraparte de add_galeria_foto)
create or replace function public.quitar_galeria_foto(p_taller_id uuid, p_url text)
returns void
language plpgsql
set search_path = ''
as $$
begin
  update public.talleres
  set galeria = array_remove(galeria, p_url)
  where id = p_taller_id;

  if not found then
    raise exception 'No tienes permiso para modificar este taller'
      using errcode = '42501';
  end if;
end;
$$;

revoke execute on function public.quitar_galeria_foto(uuid, text) from anon, public;
grant execute on function public.quitar_galeria_foto(uuid, text) to authenticated, service_role;


-- ---------------------------------------------------------------------
-- Servicios que ofrece el taller
-- ---------------------------------------------------------------------
create table if not exists public.servicios_taller (
  id            uuid primary key default gen_random_uuid(),
  taller_id     uuid not null references public.talleres (id) on delete cascade,
  nombre        text not null check (length(trim(nombre)) between 1 and 60),
  descripcion   text,
  precio_desde  numeric(12, 2) check (precio_desde is null or precio_desde >= 0),
  duracion      text,
  orden         integer not null default 0,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create index if not exists servicios_taller_taller_idx
  on public.servicios_taller (taller_id, orden, created_at);

drop trigger if exists servicios_taller_updated_at on public.servicios_taller;
create trigger servicios_taller_updated_at
  before update on public.servicios_taller
  for each row execute function public.set_updated_at();

alter table public.servicios_taller enable row level security;

drop policy if exists "servicios: todos pueden ver" on public.servicios_taller;
create policy "servicios: todos pueden ver"
  on public.servicios_taller for select to authenticated
  using (true);

drop policy if exists "servicios: el personal crea" on public.servicios_taller;
create policy "servicios: el personal crea"
  on public.servicios_taller for insert to authenticated
  with check (public.es_miembro(taller_id));

drop policy if exists "servicios: el personal edita" on public.servicios_taller;
create policy "servicios: el personal edita"
  on public.servicios_taller for update to authenticated
  using (public.es_miembro(taller_id))
  with check (public.es_miembro(taller_id));

drop policy if exists "servicios: el personal elimina" on public.servicios_taller;
create policy "servicios: el personal elimina"
  on public.servicios_taller for delete to authenticated
  using (public.es_miembro(taller_id));


-- ---------------------------------------------------------------------
-- Catálogo de trabajos: lo gestiona todo el equipo del taller
-- ---------------------------------------------------------------------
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
  select public.es_miembro(p_taller_id);
$$;

drop policy if exists "catalogo: admin o sastre crean" on public.catalogo_prendas;
drop policy if exists "catalogo: el personal crea" on public.catalogo_prendas;
create policy "catalogo: el personal crea"
  on public.catalogo_prendas for insert to authenticated
  with check (public.es_miembro(taller_id));


-- ---------------------------------------------------------------------
-- Storage: fotos del taller (portada, logo, galería y catálogo)
-- ---------------------------------------------------------------------
drop policy if exists "talleres_media: el personal ve su carpeta" on storage.objects;
create policy "talleres_media: el personal ve su carpeta"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'talleres_media'
    and public.es_miembro(((storage.foldername(name))[1])::uuid)
  );

drop policy if exists "talleres_media: el personal sube a su carpeta" on storage.objects;
create policy "talleres_media: el personal sube a su carpeta"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'talleres_media'
    and public.es_miembro(((storage.foldername(name))[1])::uuid)
  );

drop policy if exists "talleres_media: el personal borra de su carpeta" on storage.objects;
create policy "talleres_media: el personal borra de su carpeta"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'talleres_media'
    and public.es_miembro(((storage.foldername(name))[1])::uuid)
  );


-- ---------------------------------------------------------------------
-- Realtime
-- ---------------------------------------------------------------------
do $$
declare
  tabla text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach tabla in array array['talleres', 'servicios_taller', 'catalogo_prendas'] loop
      if not exists (select 1 from pg_publication_tables
                     where pubname = 'supabase_realtime' and tablename = tabla) then
        execute format('alter publication supabase_realtime add table public.%I', tabla);
      end if;
    end loop;
  end if;
end $$;

commit;
