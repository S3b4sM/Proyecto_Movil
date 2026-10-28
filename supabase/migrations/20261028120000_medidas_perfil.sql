-- =====================================================================
-- Fichas de medidas propias del cliente (medidas_perfil)
-- =====================================================================
-- Ejecutar una vez:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- Tabla nueva e independiente: no modifica medidas_clientes (la ficha
-- que registra cada taller) ni ninguna otra tabla, función o permiso.
--
-- Aquí el cliente guarda desde su perfil todas las fichas que quiera,
-- de dama o de caballero. Solo él puede crearlas, editarlas y borrarlas;
-- el personal de los talleres donde es cliente puede verlas.
--
-- datos guarda cada medida por su clave, por ejemplo:
--   {"busto": "92", "cintura": "70", "estatura": "1.65"}
-- Todo en centímetros, salvo la estatura, que va en metros.
-- Se puede ejecutar varias veces sin duplicar nada.
-- =====================================================================

begin;

create table if not exists public.medidas_perfil (
  id          uuid primary key default gen_random_uuid(),
  perfil_id   uuid not null default auth.uid()
              references public.profiles (id) on delete cascade,
  nombre      text not null check (length(trim(nombre)) > 0),
  genero      text not null check (genero in ('dama', 'caballero')),
  datos       jsonb not null default '{}'::jsonb
              check (jsonb_typeof(datos) = 'object'),
  notas       text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index if not exists medidas_perfil_perfil_id_idx
  on public.medidas_perfil (perfil_id, created_at desc);

drop trigger if exists medidas_perfil_updated_at on public.medidas_perfil;
create trigger medidas_perfil_updated_at
  before update on public.medidas_perfil
  for each row execute function public.set_updated_at();

alter table public.medidas_perfil enable row level security;

drop policy if exists "medidas_perfil: el cliente ve las suyas; el taller las de sus clientes"
  on public.medidas_perfil;
create policy "medidas_perfil: el cliente ve las suyas; el taller las de sus clientes"
  on public.medidas_perfil for select to authenticated
  using (
    perfil_id = auth.uid()
    or exists (
      select 1 from public.clientes c
      where c.perfil_id = medidas_perfil.perfil_id
        and public.es_miembro(c.taller_id)
    )
  );

drop policy if exists "medidas_perfil: el cliente crea las suyas" on public.medidas_perfil;
create policy "medidas_perfil: el cliente crea las suyas"
  on public.medidas_perfil for insert to authenticated
  with check (perfil_id = auth.uid());

drop policy if exists "medidas_perfil: el cliente edita las suyas" on public.medidas_perfil;
create policy "medidas_perfil: el cliente edita las suyas"
  on public.medidas_perfil for update to authenticated
  using (perfil_id = auth.uid())
  with check (perfil_id = auth.uid());

drop policy if exists "medidas_perfil: el cliente elimina las suyas" on public.medidas_perfil;
create policy "medidas_perfil: el cliente elimina las suyas"
  on public.medidas_perfil for delete to authenticated
  using (perfil_id = auth.uid());

commit;
